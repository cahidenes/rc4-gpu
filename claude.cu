#include <cuda_runtime.h>
#include <stdio.h>
#include <stdint.h>

#define DROP_BYTES      256
#define KEYSTREAM_LEN   16
#define MAX_RESULTS     256
#define THREADS         32

__constant__ uint8_t  d_target[KEYSTREAM_LEN];
__device__   uint32_t d_found_count = 0;

struct FoundKey { uint32_t key; };

__global__ __launch_bounds__(THREADS, 16)
void rc4_brute_kernel(uint32_t key_start, uint32_t key_count,
                      FoundKey* __restrict__ results)
{
    // smem layout: [256][32] — thread L always hits bank L, zero conflicts
    __shared__ uint8_t smem[256 * THREADS];

    const int      lane    = threadIdx.x;
    const uint32_t idx     = blockIdx.x * THREADS + lane;
    if (idx >= key_count) return;

    const uint32_t key_int = key_start + idx;
    const uint8_t  k0 =  key_int        & 0xFF;
    const uint8_t  k1 = (key_int >>  8) & 0xFF;
    const uint8_t  k2 = (key_int >> 16) & 0xFF;
    const uint8_t  k3 = (key_int >> 24) & 0xFF;

    // Precompute key array for indexed access inside loops
    const uint8_t key[4] = { k0, k1, k2, k3 };

    // ── Init S-box ────────────────────────────────────────────────────────────
    #pragma unroll 4
    for (int i = 0; i < 256; i++)
        smem[i * THREADS + lane] = (uint8_t)i;

    __syncwarp();

    // ─────────────────────────────────────────────────────────────────────────
    // KSA — unrolled ×2, two independent (i0,j0) and (i1,j1) chains
    //
    // Iteration i=0 and i=1 are issued back-to-back with no dependency
    // between them — the GPU scheduler can dual-issue or interleave their
    // smem reads while the other chain's swap is in flight.
    //
    // j1 depends on j0 only at the boundary every 2 iterations, but the
    // smem reads for iteration i+1 are independent of the swap at i,
    // so the hardware finds ILP naturally.
    // ─────────────────────────────────────────────────────────────────────────
    {
        uint8_t j = 0;

        #pragma unroll 1
        for (int i = 0; i < 256; i += 2) {
            // ── Lane A: index i ───────────────────────────────────────────────
            uint8_t siA = smem[ i      * THREADS + lane];
            j += siA + key[ i      & 3];
            uint8_t sjA = smem[(uint32_t)j * THREADS + lane];
            // ── Lane B: index i+1 (reads smem before A's write lands) ─────────
            // j for B depends on j after A's update — unavoidable scalar dep,
            // but the smem READ of siB is independent and fires early.
            uint8_t siB = smem[(i + 1) * THREADS + lane];  // independent read
            // commit A's swap
            smem[ i      * THREADS + lane] = sjA;
            smem[(uint32_t)j * THREADS + lane] = siA;
            // now update j for B and commit B's swap
            j += siB + key[(i + 1) & 3];
            uint8_t sjB = smem[(uint32_t)j * THREADS + lane];
            smem[(i + 1) * THREADS + lane] = sjB;
            smem[(uint32_t)j * THREADS + lane] = siB;
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // DROP — unrolled ×2, same dual-lane ILP trick
    //
    // ii advances strictly by 1 each step, so ii_A and ii_B = ii_A+1 are
    // both known at unroll time. Both smem[ii_A] and smem[ii_B] reads are
    // issued before either swap write — two independent L1 loads in flight.
    // ─────────────────────────────────────────────────────────────────────────
    {
        uint8_t ii = 0, jj = 0;

        #pragma unroll 1
        for (int n = 0; n < DROP_BYTES; n += 2) {
            // ── Step A ────────────────────────────────────────────────────────
            uint8_t iiA = ii + 1;
            uint8_t siA = smem[(uint32_t)iiA * THREADS + lane];  // load A — independent

            // ── Step B — ii_B is known now, load fires before A's swap ────────
            uint8_t iiB = ii + 2;
            uint8_t siB = smem[(uint32_t)iiB * THREADS + lane];  // load B — independent of A

            // commit A
            jj += siA;
            uint8_t sjA = smem[(uint32_t)jj * THREADS + lane];
            smem[(uint32_t)iiA * THREADS + lane] = sjA;
            smem[(uint32_t)jj  * THREADS + lane] = siA;

            // commit B (jj already updated by A)
            jj += siB;
            uint8_t sjB = smem[(uint32_t)jj * THREADS + lane];
            smem[(uint32_t)iiB * THREADS + lane] = sjB;
            smem[(uint32_t)jj  * THREADS + lane] = siB;

            ii += 2;
        }

        // ── PRGA byte 0 — fast exit for 255/256 keys ─────────────────────────
        {
            ++ii;
            uint8_t si = smem[(uint32_t)ii * THREADS + lane];
            jj += si;
            uint8_t sj = smem[(uint32_t)jj * THREADS + lane];
            smem[(uint32_t)ii * THREADS + lane] = sj;
            smem[(uint32_t)jj * THREADS + lane] = si;
            uint8_t ks = smem[(uint8_t)(si + sj) * THREADS + lane];
            if (ks != d_target[0]) return;
        }

        // ── PRGA bytes 1..N ───────────────────────────────────────────────────
        #pragma unroll
        for (int n = 1; n < KEYSTREAM_LEN; n++) {
            ++ii;
            uint8_t si = smem[(uint32_t)ii * THREADS + lane];
            jj += si;
            uint8_t sj = smem[(uint32_t)jj * THREADS + lane];
            smem[(uint32_t)ii * THREADS + lane] = sj;
            smem[(uint32_t)jj * THREADS + lane] = si;
            if (smem[(uint8_t)(si + sj) * THREADS + lane] != d_target[n]) return;
        }
    }

    uint32_t slot = atomicAdd(&d_found_count, 1);
    if (slot < MAX_RESULTS) results[slot].key = key_int;
}

int main(void)
{
    const uint64_t TOTAL_KEYS = 1ULL << 32;
    const uint32_t BATCH      = 1u << 27;
    const uint32_t NSTREAMS   = 4;

    uint8_t h_target[KEYSTREAM_LEN] = {
        0xDE,0xAD,0xBE,0xEF,0x01,0x23,0x45,0x67,
        0x89,0xAB,0xCD,0xEF,0x11,0x22,0x33,0x44
    };
    cudaMemcpyToSymbol(d_target, h_target, KEYSTREAM_LEN);

    int dev; cudaGetDevice(&dev);
    cudaDeviceProp prop; cudaGetDeviceProperties(&prop, dev);
    printf("GPU: %s  |  smem/block: %zu KB\n",
           prop.name, prop.sharedMemPerBlock / 1024);

    FoundKey* d_results;
    cudaMalloc(&d_results, MAX_RESULTS * sizeof(FoundKey));

    cudaStream_t streams[NSTREAMS];
    for (int s = 0; s < NSTREAMS; s++) cudaStreamCreate(&streams[s]);

    cudaEvent_t t0, t1;
    cudaEventCreate(&t0); cudaEventCreate(&t1);
    cudaEventRecord(t0);

    for (uint64_t base = 0; base < TOTAL_KEYS; base += BATCH) {
        int      sid    = (base / BATCH) % NSTREAMS;
        uint32_t count  = (uint32_t)min((uint64_t)BATCH, TOTAL_KEYS - base);
        uint32_t blocks = (count + THREADS - 1) / THREADS;
        rc4_brute_kernel<<<blocks, THREADS, 0, streams[sid]>>>(
            (uint32_t)base, count, d_results);
    }

    for (int s = 0; s < NSTREAMS; s++) cudaStreamSynchronize(streams[s]);
    cudaEventRecord(t1); cudaEventSynchronize(t1);
    float ms; cudaEventElapsedTime(&ms, t0, t1);

    uint32_t h_found = 0;
    cudaMemcpyFromSymbol(&h_found, d_found_count, sizeof(uint32_t));
    printf("Done in %.3f s  |  Keys found: %u\n", ms / 1000.f, h_found);

    if (h_found) {
        uint32_t n = min(h_found, (uint32_t)MAX_RESULTS);
        FoundKey* h_res = new FoundKey[n];
        cudaMemcpy(h_res, d_results, n * sizeof(FoundKey), cudaMemcpyDeviceToHost);
        for (uint32_t i = 0; i < n; i++) {
            uint32_t k = h_res[i].key;
            printf("  KEY: %02X %02X %02X %02X\n",
                   k&0xFF, (k>>8)&0xFF, (k>>16)&0xFF, (k>>24)&0xFF);
        }
        delete[] h_res;
    }

    for (int s = 0; s < NSTREAMS; s++) cudaStreamDestroy(streams[s]);
    cudaFree(d_results);
    return 0;
}