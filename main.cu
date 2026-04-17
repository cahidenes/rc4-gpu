#include <cuda_runtime.h>
#include <cuda_runtime_api.h>
#include <stdio.h>

#define KEYLEN 3
#define DROP 256
#define RNGLEN 10

typedef unsigned int uint;
typedef unsigned char uchar;

__device__ void swap(uint *arr, uchar i, uchar j) {
    uint tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
}

__global__ void keySearch() {

    uint key[] = { blockIdx.x, threadIdx.x, 0};
    uint state[256];
    uint rng[] = {144,226,185,161,192,43,68,20,36,108};

    for (key[2] = 0; key[2] < 256; key[2]++) {
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            printf("\r%3d / 256   ", key[2]+1);
        }

        uint i = 0, j = 0, k = 0;
        
        // state init
        for (i = 0; i < 256; i++) {
            state[i] = i;
        }

        // key schedule
        for (i = 0; i < 256; i++) {
            j += state[i] + key[i % KEYLEN];
            swap(state, i, j);
        }

        // drop
        i = 0;
        j = 0;
        k = 0;
        for (int _ = 0; _ < DROP; _++) {
            i++;
            j += state[(uchar)i];
            swap(state, i, j);
        }

        // prng
        for (k = 0; k < RNGLEN; k++) {
            i++;
            j += state[(uchar)i];
            swap(state, i, j);
            uint output = state[(uchar)((state[(uchar)i] + state[(uchar)j]))];
            if (output != rng[k]) break;
        }

        // check
        if (k == RNGLEN) {
            printf("Found key: %c%c%c", key[0], key[1], key[2]);
        }
    }
}

int main() {
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);

    cudaEventRecord(start);

    keySearch<<<256, 256>>>();
    cudaDeviceSynchronize();
    printf("\n");
    cudaError_t err = cudaGetLastError();
    if (err != cudaSuccess) {
        printf("CUDA error: %s\n", cudaGetErrorString(err));
        exit(1);
    }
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