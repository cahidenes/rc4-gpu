#include <cuda_runtime.h>
#include <cuda_runtime_api.h>
#include <stdio.h>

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

__device__ void swap(uint arr[256][THREADS], uchar i, uint j, uint t) {
    uint tmp = arr[i][t];
    uchar j0 = j >>  0;
    uchar j1 = j >>  8;
    uchar j2 = j >> 16;
    uchar j3 = j >> 24;
    arr[i][t] = arr[j0][t] & 0x000000FF |
                arr[j1][t] & 0x0000FF00 | 
                arr[j2][t] & 0x00FF0000 | 
                arr[j3][t] & 0xFF000000;
    arr[j0][t] = (arr[j0][t] & 0xFFFFFF00) | (tmp & 0x000000FF);
    arr[j1][t] = (arr[j1][t] & 0xFFFF00FF) | (tmp & 0x0000FF00);
    arr[j2][t] = (arr[j2][t] & 0xFF00FFFF) | (tmp & 0x00FF0000);
    arr[j3][t] = (arr[j3][t] & 0x00FFFFFF) | (tmp & 0xFF000000);
}

__device__ uint byteadd(uint a, uint b) {
    return __vadd4(a, b);
}

__device__ uint byteadd3(uint a, uint b, uint c) {
    return
        (((a&0xFF00FFU) + (b&0xFF00FFU) + (c&0xFF00FFU)) & 0xFF00FFU) |
        (((a&0xFF00FF00U) + (b&0xFF00FF00U) + (c&0xFF00FF00U)) & 0xFF00FF00U);
}

__global__ void keySearch() {
    uint n = blockIdx.x * blockDim.x + threadIdx.x;
    if (n >= 256*256*256) return;
    uint t = threadIdx.x;

    uint key[] = { (n >> 16)*0x01010101, ((n >> 8) & 0xFF)*0x01010101, (n & 0xFF)*0x01010101, 0};
    __shared__ uint sd[256][THREADS];
    uint rng[] = {190,170,77,69,233,83,34,153,156,53};

    key[3] = 0x03020100;
    if ((n & 0xFFFF) == 0)
        printf("\r%3d / 256     ", (n >> 16)+1);
    while (1) {

        uchar i = 0, k = 0;
        uint j = 0;
        
        // state init
        while (1) {
            sd[i][t] = i * 0x01010101;
            if (i == 255) break;
            i++;
        }

        // key schedule
        i = 0;
        while (1) {
            j = byteadd3(j, sd[i][t], key[i % KEYLEN]);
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
            j = byteadd(j, sd[(uchar)i][t]);
            swap(sd, i, j, t);
        }

        // prng
        uchar doru = 0xF;
        for (k = 0; k < RNGLEN; k++) {
            i++;
            j = byteadd(j, sd[(uchar)i][t]);
            swap(sd, i, j, t);
            for (uchar l = 0; l < 4; l++) {
                uchar output = sd[(uchar)(((sd[(uchar)i][t]>>(l*8)) + (sd[(uchar)(j>>(l*8))][t]>>(l*8))))][t]>>(l*8);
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
}

int main() {
    cudaEvent_t start, stop;
    cudaEventCreate(&start);
    cudaEventCreate(&stop);

    cudaEventRecord(start);

    keySearch<<<(256*256*256+THREADS-1)/THREADS, THREADS>>>();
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