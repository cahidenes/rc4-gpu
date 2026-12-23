#include <cuda_runtime.h>
#include <cuda_runtime_api.h>
#include <stdio.h>

// #define PRINT

#define KEYLEN 4
#define DROP 0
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
    if (n >= 65536) return;
    int t = threadIdx.x;

    uchar key[] = { (uchar)(n >> 8), (uchar)n, 0, 0};
    __shared__ uchar sd[256][THREADS];
    const uchar rng[] = {0xde, 0xad, 0xbe, 0xef, 0x01, 0x23, 0x45, 0x67, 0x89, 0xab};
    // const uchar rng[] = {193,61,151,186,145,207,92,210,9,54}; // Key: _ITU_

    key[2] = 0;
    while (1) {
        key[3] = 0;
#ifdef PRINT
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            printf("\r%3d / 256   ", key[2]+1);
        }
#endif

        while (1) {
            uchar i = 0, j = 0, k = 0;
            
            // state init
            while (1) {
                sd[i][t] = i;
                if (i == 255) break;
                i++;
            }

            // key schedule
            i = 0;
            while (1) {
                j += sd[i][t] + key[i % KEYLEN];
                swap(sd, i, j, t);
                if (i == 255) break;
                i++;
            }

            // drop
            i = 0;
            j = 0;
            k = 0;
            for (int _ = 0; _ < DROP; _++) {
                i++;
                j += sd[(uchar)i][t];
                swap(sd, i, j, t);
            }

            // prng
            for (k = 0; k < RNGLEN; k++) {
                i++;
                j += sd[(uchar)i][t];
                swap(sd, i, j, t);
                uint output = sd[(uchar)((sd[(uchar)i][t] + sd[(uchar)j][t]))][t];
                if (output != rng[k]) break;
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
        if (key[2] == 255) break;
        key[2]++;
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

    keySearch<<<(65536+THREADS-1)/THREADS, THREADS>>>(d_result);
    ERR
#ifdef PRINT
    cudaDeviceSynchronize();
    ERR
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
    printf("Time: %.4f seconds\n", seconds);
    float search_space = pow(2, KEYLEN*8.0);
    float search_space_per_second = search_space / seconds;
    float searched_bits = log2(search_space_per_second);
    printf("%.2f bits / second\n", searched_bits);

    cudaEventDestroy(start);
    cudaEventDestroy(stop); 
}