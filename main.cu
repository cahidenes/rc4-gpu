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
    uint n = blockIdx.x * blockDim.x + threadIdx.x;
    if (n >= 256*256*256) return;
    int t = threadIdx.x;

    uchar key[] = { (uchar)(n >> 16), (uchar)(n >> 8), (uchar)n, 0};
    __shared__ uchar sd[256][THREADS];
    const uchar rng[] = {40,57,156,192,76,53,177,168,210,24}; // Key: ITU!
    // const uchar rng[] = {193,61,151,186,145,207,92,210,9,54}; // Key: _ITU_

#ifdef PRINT
    if ((n & 0xFFFF) == 0)
        printf("\r%3d / 256     ", (n >> 16)+1);
#endif

    key[3] = 0;
    while (1) {

        uchar i = t, j = 0, k = 0;
        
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

        // key schedule
        i = 0;
        uchar j1;
        uchar tmp1, tmp2, tmp3;
        uchar inew, i1new;
        #pragma unroll
        while (1) {
            tmp1 = sd[i][t];
            tmp2 = sd[i+1][t];

            j1 = j + tmp1 + key[i & 3];

            if (j1 == i+1) tmp3 = tmp1;
            else tmp3 = tmp2;

            j = j1 + tmp3 + key[(i+1) & 3];

            i1new = sd[j][t];
            if (j1 == i+1) {
                inew = tmp2;
            } else {
                inew = sd[j1][t];
                sd[j1][t] = tmp1;
            }

            sd[i][t] = inew;
            sd[i+1][t] = i1new;
            sd[j][t] = tmp3;

            if (i == 254) break;
            i += 2;
        }

        // drop
        i = 0;
        j = 0;
        k = 0;
        uchar im1;
        #pragma unroll
        for (int _ = 0; _ < DROP/2; _++) {
            i += 2;
            im1 = i-1;

            tmp1 = sd[im1][t];
            tmp2 = sd[i][t];

            j1 = j + tmp1;
            if (j1 == i) tmp3 = tmp1;
            else tmp3 = tmp2;

            j = j1 + tmp3;

            i1new = sd[j][t];
            if (j1 == i) {
                inew = tmp2;
            } else {
                inew = sd[j1][t];
                sd[j1][t] = tmp1;
            }

            sd[im1][t] = inew;
            sd[i][t] = i1new;
            sd[j][t] = tmp3;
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
        if (key[3] == 255) break;
        key[3]++;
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

    keySearch<<<(256*256*256+THREADS-1)/THREADS, THREADS>>>(d_result);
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