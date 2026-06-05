#include <cuda_runtime.h>
#include <cuda_runtime_api.h>
#include <stdio.h>

#define PRINT

#define KEYLEN 4
#define DROP 256
#define RNGLEN 10
#define THREADS 32

#define ERR {\
    cudaError_t err = cudaGetLastError(); \
    if (err != cudaSuccess) { \
        printf("CUDA error: %s\n", cudaGetErrorString(err)); \
        exit(1); \
    } \
}

typedef unsigned int uint;
typedef unsigned char uchar;

__device__ void swap(uchar arr[256][THREADS], uchar i, uchar j, int t) {
    uchar tmp = arr[i][t];
    arr[i][t] = arr[j][t];
    arr[j][t] = tmp;
}


__global__ void keySearch(char* result) {
    int t = threadIdx.x >> 1;
    int w = threadIdx.x & 1;
    uint n = blockIdx.x * THREADS + t;
    if (n >= 256*256*256) return;

    uchar key[] = { (uchar)(n >> 16), (uchar)(n >> 8), (uchar)n, 0};
    if (n < 4805617 || n > 4805727) return;

    __shared__ uchar sd[256][THREADS];
    const uchar rng[] = {190,170,77,69,233,83,34,153,156,53}; // Key: ITU!
    // const uchar rng[] = {193,61,151,186,145,207,92,210,9,54}; // Key: _ITU_

#ifdef PRINT
    if ((n & 0xFFFF) == 0)
        printf("\r%3d / 256     ", (n >> 16)+1);
#endif

    key[3] = 33;
    while (1) {

        uchar i = t, j = 0, k = 0;
        int s;

        if (w == 0) {
        
            // state init
            #pragma unroll
            while (1) {
                uint4* vecsd = (uint4*)sd[i];
                uint4 val;
                uint v = i * 0x01010101;
                val.x = v; val.y = v; val.z = v; val.w = v;
                #pragma unroll
                for (int l = 0; l < THREADS/16; l++) {
                    vecsd[l] = val;
                }
                i += THREADS;
                if (i == t) break;
            }
        
        }

        __syncthreads();

        // key schedule
        uchar jt, ii, jj;
        i = 0, j = 0;
        for (s = 0; s < 128; s++) {
            jt = j + sd[i][t] + key[i % KEYLEN];
            if (jt == i+1)
                j = (jt + sd[i][t] + key[i % KEYLEN]);
            else
                j = (jt + sd[(uchar)(i+1)][t] + key[(i+1) % KEYLEN]);
            i += 2;

            ii = i - 2 + w;
            jj = j * w + jt * (1-w);

            if (jj == ii+1-w*2 && w == 0) {
                if (n == 4805717) {
                    printf("w=%d, conflict swap(%d, %d)\n", w, ii, jj);
                }
                swap(sd, ii, jj, t);
            }
            __syncthreads();
            if (jj != ii+1-w*2) {
                if (n == 4805717) {
                    printf("w=%d, swap(%d, %d)\n", w, ii, jj);
                }
                swap(sd, ii, jj, t);
            }
            __syncthreads();
            if (jj == ii+1-w*2 && w == 1) {
                if (n == 4805717) {
                    printf("w=%d, conflict swap(%d, %d)\n", w, ii, jj);
                }
                swap(sd, ii, jj, t);
            }

            __syncthreads();
        }

        // if (w == 0) {
        //     i = 0;
        //     #pragma unroll
        //     while (1) {
        //         j += sd[i][t] + key[i & 3];
        //         if (n == 4805717) printf("swap(%3d, %3d)\n", i, j);
        //         swap(sd, i, j, t);
        //         if (i == 255) break;
        //         i++;
        //     }
        // }

            if (n == 4805717 && w == 0) {
                for (int s = 0; s < 256; s++) {
                    printf("%02x ", sd[s][t]);
                }
                printf("\n");
            }

        __syncthreads();

        if (w == 0) {

            // drop
            i = 0;
            j = 0;
            k = 0;
            #pragma unroll
            for (int _ = 0; _ < DROP; _++) {
                i++;
                j += sd[i][t];
                swap(sd, i, j, t);
            }


            // prng
            #pragma unroll
            for (k = 0; k < RNGLEN; k++) {
                i++;
                j += sd[i][t];
                uint output = sd[(uchar)((sd[i][t] + sd[j][t]))][t];
                if (output != rng[k]) break;
                swap(sd, i, j, t);
            }


            // check
            if (k == RNGLEN) {
                result[0] = key[0];
                result[1] = key[1];
                result[2] = key[2];
                result[3] = key[3];
    #ifdef PRINT
                printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]);
    #endif
            }
        }
        __syncthreads();
        if (key[3] == 255) break;
        key[3]++;
        break;
    }
}

int main() {
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);

    cudaEventRecord(start);

    char* h_result = (char*)malloc(KEYLEN+1);
    char* d_result;
    cudaMalloc(&d_result, KEYLEN);

    keySearch<<<(256*256*256+THREADS-1)/THREADS, (THREADS<<1)>>>(d_result);
    cudaDeviceSynchronize();
    ERR
#ifdef PRINT
    printf("\n");
#else
    cudaMemcpy(h_result, d_result, KEYLEN, cudaMemcpyDeviceToHost);
    h_result[KEYLEN] = 0;
    printf("Found Key: %s\n", h_result);
#endif
    cudaEventRecord(stop);
    cudaEventSynchronize(stop);

    float seconds = 0;
    cudaEventElapsedTime(&seconds, start, stop);
    seconds /= 1000;
    printf("Time: %.2f seconds\n", seconds);
    float search_space = pow(2, KEYLEN*8.0);
    float search_space_per_second = search_space / seconds;
    float searched_bits = log2(search_space_per_second);
    printf("%.2f bits / second\n", searched_bits);

    cudaEventDestroy(start);
    cudaEventDestroy(stop); 
}