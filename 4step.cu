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

__device__ void swap(uchar arr[64][THREADS][4], uchar i, uchar j, int t) {
    uchar tmp = arr[i>>2][t][i&3];
    arr[i>>2][t][i&3] = arr[j>>2][t][j&3];
    arr[j>>2][t][j&3] = tmp;
}


__global__ void keySearch(char* result) {
    uint n = blockIdx.x * blockDim.x + threadIdx.x;
    if (n >= 256*256*256) return;
    int t = threadIdx.x;

    uchar key[] = { (uchar)(n >> 16), (uchar)(n >> 8), (uchar)n, 0};
    __shared__ uchar sd[64][THREADS][4];
    // const uchar rng[] = {40,57,156,192,76,53,177,168,210,24}; // Key: abcd
    // const uchar rng[] = {140,80,139,59,169,152,92,80,182,188}; // Key: CPUZ
    const uchar rng[] = {190,170,77,69,233,83,34,153,156,53}; // Key: ITU!
    // const uchar rng[] = {193,61,151,186,145,207,92,210,9,54}; // Key: _ITU_

#ifdef PRINT
    if ((n & 0xFFFF) == 0)
        printf("\r%3d / 256     ", (n >> 16)+1);
#endif

    key[3] = 0;
    while (1) {

        uchar i = 0, j = 0, k = 0;
        
        // state init
        #pragma unroll
        for (i = 0; i < 64; i++) {
            uint* sdui = (uint*)sd[i][t];
            *sdui = 0x03020100 + 0x04040404 * i;
        }

        // key schedule
        i = 0;
        uchar j1, j2, j3;
        uchar sdi, sdi1, sdi2, sdi3;
        uchar tmp, tmp1, tmp2, tmp3, tmp4;
        uchar sdi1new, sdi2new, sdi3new;
        uchar inew, i1new;
        #pragma unroll
        while (1) {
            sdi = sd[i>>2][t][0];
            sdi1 = sd[i>>2][t][1];
            sdi2 = sd[i>>2][t][2];
            sdi3 = sd[i>>2][t][3];

            sdi1new = sdi1;
            sdi2new = sdi2;
            sdi3new = sdi3;

            j1 = j + sdi + key[0];

            if (j1 == i+1) sdi1new = sdi;
            if (j1 == i+2) sdi2new = sdi;
            if (j1 == i+3) sdi3new = sdi;

            j2 = j1 + sdi1new + key[1];

            if (j2 == i+2) sdi2new = sdi1;
            if (j2 == i+3) sdi3new = sdi1;

            j3 = j2 + sdi2new + key[2];

            if (j3 == i+3) sdi3new = sdi2;

            j = j3 + sdi3new + key[3];


            tmp1 = sdi;
            tmp2 = sdi1new;
            tmp3 = sdi2new;
            tmp4 = sdi3new;

            sdi = sd[j1>>2][t][j1&3];

            if (j2 == j1) sdi1 = tmp1;
            else if (i == j2) sdi1 = sdi;
            else          sdi1 = sd[j2>>2][t][j2&3];

            if (j3 == j1)       sdi2 = tmp1;
            else if (j3 == j2)  sdi2 = tmp2;
            else if (j3 == i)   sdi2 = sdi;
            else if (j3 == i+1) sdi2 = sdi1;
            else                sdi2 = sd[j3>>2][t][j3&3];

            if (j == j1)       sdi3 = tmp1;
            else if (j == j2)  sdi3 = tmp2;
            else if (j == j3)  sdi3 = tmp3;
            else if (j == i)   sdi3 = sdi;
            else if (j == i+1) sdi3 = sdi1;
            else if (j == i+2) sdi3 = sdi2;
            else               sdi3 = sd[j>>2][t][j&3];

            sd[i>>2][t][0] = sdi;
            sd[i>>2][t][1] = sdi1;
            sd[i>>2][t][2] = sdi2;
            sd[i>>2][t][3] = sdi3;

            if (i+1 != j1 && i+2 != j1 && i+3 != j1) sd[j1>>2][t][j1&3] = tmp1;
            if (i+2 != j2 && i+3 != j2) sd[j2>>2][t][j2&3] = tmp2;
            if (i+3 != j3) sd[j3>>2][t][j3&3] = tmp3;
            sd[j>>2][t][j&3] = tmp4;


            // if (i == j1) sd[j1][t] = tmp1;
            // if (i == j2 || i+1 == j2) sd[j2][t] = tmp2;
            // if (i == j3 || i+1 == j3 || i+2 == j3) sd[j3][t] = tmp3;
            // if (i == j  || i+1 == j  || i+2 == j  || j+3 == j) sd[j][t] = tmp4;
            

            if (i == 252) break;
            i += 4;
        }

        // while(1) {
        //     j += sd[i][t] + key[i & 3];
        //     swap(sd, i, j, t);
        //     if (i == 255) break;
        //     i++;
        // }

        // drop
        i = 0;
        j = 0;
        k = 0;
        uchar im1;
        #pragma unroll
        for (int _ = 0; _ < DROP/2; _++) {
            i += 2;
            im1 = i-1;

            tmp1 = sd[im1>>2][t][im1&3];
            tmp2 = sd[i>>2][t][i&3];

            j1 = j + tmp1;
            if (j1 == i) tmp3 = tmp1;
            else tmp3 = tmp2;

            j = j1 + tmp3;

            i1new = sd[j>>2][t][j&3];
            if (j1 == i) {
                inew = tmp2;
            } else {
                inew = sd[j1>>2][t][j1&3];
                sd[j1>>2][t][j1&3] = tmp1;
            }

            sd[im1>>2][t][im1&3] = inew;
            sd[i>>2][t][i&3] = i1new;
            sd[j>>2][t][j&3] = tmp3;
        }

        // prng
        #pragma unroll
        for (k = 0; k < RNGLEN; k++) {
            i++;
            j += sd[i>>2][t][i&3];
            uchar x = sd[i>>2][t][i&3] + sd[j>>2][t][j&3];
            uint output = sd[x>>2][t][x&3];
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