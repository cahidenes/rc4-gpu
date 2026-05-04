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

__device__ void swap(uint *arr, uchar i, uint j) {
    uint tmp = arr[i];
    uchar j0 = j >>  0;
    uchar j1 = j >>  8;
    uchar j2 = j >> 16;
    uchar j3 = j >> 24;
    arr[i] = arr[j0] & 0x000000FF |
             arr[j1] & 0x0000FF00 | 
             arr[j2] & 0x00FF0000 | 
             arr[j3] & 0xFF000000;
    arr[j0] = (arr[j0] & 0xFFFFFF00) | (tmp & 0x000000FF);
    arr[j1] = (arr[j1] & 0xFFFF00FF) | (tmp & 0x0000FF00);
    arr[j2] = (arr[j2] & 0xFF00FFFF) | (tmp & 0x00FF0000);
    arr[j3] = (arr[j3] & 0x00FFFFFF) | (tmp & 0xFF000000);
}

__device__ uint byteadd(uint a, uint b) {
    return
        (((a&0xFF00FFU) + (b&0xFF00FFU)) & 0xFF00FFU) |
        (((a&0xFF00FF00U) + (b&0xFF00FF00U)) & 0xFF00FF00U);
}

__device__ uint byteadd3(uint a, uint b, uint c) {
    return
        (((a&0xFF00FFU) + (b&0xFF00FFU) + (c&0xFF00FFU)) & 0xFF00FFU) |
        (((a&0xFF00FF00U) + (b&0xFF00FF00U) + (c&0xFF00FF00U)) & 0xFF00FF00U);
}

__global__ void keySearch() {
    uint t = blockIdx.x * blockDim.x + threadIdx.x;
    if (t >= 65536) return;

    uint key[] = { (t >> 8)*0x01010101, (t & 0xFF)*0x01010101, 0, 0};
    __shared__ uint sd[258*32];
    uint *state = sd + 258 * threadIdx.x;
    uint rng[] = {190,170,77,69,233,83,34,153,156,53};

    key[2] = 0;
    while (1) {
        key[3] = 0x03020100;
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            printf("\r%3d / 256   ", (uchar)key[2]+1);
        }
        while (1) {

            uchar i = 0, k = 0;
            uint j = 0;
            
            // state init
            while (1) {
                state[i] = i * 0x01010101;
                if (i == 255) break;
                i++;
            }

            // key schedule
            i = 0;
            while (1) {
                j = byteadd3(j, state[i], key[i % KEYLEN]);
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
                j = byteadd(j, state[(uchar)i]);
                swap(state, i, j);
            }

            // prng
            uchar doru = 0xF;
            for (k = 0; k < RNGLEN; k++) {
                i++;
                j = byteadd(j, state[(uchar)i]);
                swap(state, i, j);
                for (uchar l = 0; l < 4; l++) {
                    uchar output = state[(uchar)(((state[(uchar)i]>>(l*8)) + (state[(uchar)(j>>(l*8))]>>(l*8))))]>>(l*8);
                    uchar res = rng[k] != output;
                    doru &= ~(res << l);
                }
                if (!doru) break;
            }

            switch (doru) {
                case 1:
                    printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]);
                    break;
                case 2:
                    printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]+1);
                    break;
                case 4:
                    printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]+2);
                    break;
                case 8:
                    printf("Found key: %c%c%c%c", key[0], key[1], key[2], key[3]+3);
                    break;
                default:
                    break;
            }

            if (key[3] == 0xFFFEFDFC) break;
            key[3] += 0x04040404;
        }
        if (key[2] == 0xFFFFFFFF) break;
        key[2] += 0x01010101;
    }
}

int main() {
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);

    cudaEventRecord(start);

    keySearch<<<2048, 32>>>();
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