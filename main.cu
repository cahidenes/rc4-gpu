#include <cuda_runtime.h>
#include <cuda_runtime_api.h>
#include <stdio.h>

#define KEYLEN 4
#define DROP 256
#define RNGLEN 10
#define ERR {\
    cudaError_t err = cudaGetLastError(); \
    if (err != cudaSuccess) { \
        printf("CUDA error: %s\n", cudaGetErrorString(err)); \
        exit(1); \
    } \
}

typedef unsigned int uint;
typedef unsigned char uchar;

__device__ void swap(uchar *arr, uchar i, uchar j) {
    uchar tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
}

#define THREADS 160

__global__ void keySearch() {
    uint t = blockIdx.x * blockDim.x + threadIdx.x;
    if (t >= 65536) return;

    uchar key[] = { (uchar)(t >> 8), (uchar)t, 0, 0};
    __shared__ uchar sd[258*THREADS];
    uchar *state = sd + 258 * threadIdx.x;
    const uchar rng[] = {190,170,77,69,233,83,34,153,156,53};

    key[2] = 0;
    while (1) {
        key[3] = 0;
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            printf("\r%3d / 256   ", key[2]+1);
        }
        while (1) {

            uchar i = 0, j = 0, k = 0;
            
            // state init
            while (1) {
                state[i] = i;
                if (i == 255) break;
                i++;
            }

            // key schedule
            i = 0;
            while (1) {
                j += state[i] + key[i & 3];
                swap(state, i, j);
                if (i == 255) break;
                i++;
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
                printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]);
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

    keySearch<<<(65536+THREADS-1)/THREADS, THREADS>>>();
    ERR
    cudaDeviceSynchronize();
    ERR
    printf("\n");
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