#include <bits/time.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>

unsigned int state[256];
unsigned int key[] = {0, 0, 0};
unsigned char rng[] = {144,226,185,161,192,43,68,20,36,108};
int drop = 256;

#define CARRY_MASK 0x01010100

void swap(unsigned int *arr, unsigned char i, unsigned int j) {
    unsigned int tmp = arr[i];
    unsigned char j0 = j >>  0;
    unsigned char j1 = j >>  8;
    unsigned char j2 = j >> 16;
    unsigned char j3 = j >> 24;
    arr[i] = arr[j0] & 0x000000FF |
             arr[j1] & 0x0000FF00 | 
             arr[j2] & 0x00FF0000 | 
             arr[j3] & 0xFF000000;
    arr[j0] = (arr[j0] & 0xFFFFFF00) | (tmp & 0x000000FF);
    arr[j1] = (arr[j1] & 0xFFFF00FF) | (tmp & 0x0000FF00);
    arr[j2] = (arr[j2] & 0xFF00FFFF) | (tmp & 0x00FF0000);
    arr[j3] = (arr[j3] & 0x00FFFFFF) | (tmp & 0xFF000000);
}


unsigned int byteadd0(unsigned int a, unsigned int b) {
    return
        (((a&0xFF00FFU) + (b&0xFF00FFU)) & 0xFF00FFU) |
        (((a&0xFF00FF00U) + (b&0xFF00FF00U)) & 0xFF00FF00U);
}

unsigned int byteadd03(unsigned int a, unsigned int b, unsigned int c) {
    return
        (((a&0xFF00FFU) + (b&0xFF00FFU) + (c&0xFF00FFU)) & 0xFF00FFU) |
        (((a&0xFF00FF00U) + (b&0xFF00FF00U) + (c&0xFF00FF00U)) & 0xFF00FF00U);
}

unsigned int byteadd1(unsigned int a, unsigned int b) {
    return
        ((a + b) & 0xFF) |
        (((a&0xFF00) + (b&0xFF00)) & 0xFF00) |
        (((a&0xFF0000) + (b&0xFF0000)) & 0xFF0000) |
        ((a&0xFF000000) + (b&0xFF000000));
}

unsigned int byteadd2(unsigned int a, unsigned int b) {
    unsigned int c = a + b;
    unsigned int cry = ((a ^ b ^ c) & CARRY_MASK);
    if ((!(c & 0xFF0000))) c += (cry&0x10000)<<8;
    if ((!(c & 0xFF00))) c += (cry&0x100)<<8;
    c -= cry;
    return c;
}

unsigned int byteadd3(unsigned int a, unsigned int b) {
    const unsigned int LOW7  = 0x7F7F7F7F;
    const unsigned int HIGH1 = 0x80808080;

    return ((a & LOW7) + (b & LOW7)) ^ ((a ^ b) & HIGH1);
}

int main() {
    unsigned int keylen = sizeof(key) / sizeof(key[0]);
    unsigned int rnglen = sizeof(rng) / sizeof(rng[0]);
    printf("Keylength: %d\n", keylen);
    printf("Rnglength: %d\n", rnglen);

    struct timespec start, end;
    clock_gettime(1, &start);

    for (int key0 = 0; key0 < 256; key0++) {
        key[0] = key0 * 0x01010101;
        printf("\r%3d / 256   ", key0+1);
        fflush(stdout);
        key[1] = 0;
        while (1) {
            key[2] = 0x03020100;
            while (1) {
                unsigned int i = 0, j = 0, k = 0;
                
                // state init
                for (i = 0; i < 256; i++) {
                    state[i] = i * 0x01010101;
                }

                // key schedule
                for (i = 0; i < 256; i++) {
                    j = byteadd03(j, state[i], key[i % keylen]);
                    swap(state, i, j);
                }

                // drop
                i = 0;
                j = 0;
                k = 0;
                for (int _ = 0; _ < drop; _++) {
                    i++;
                    j = byteadd0(j, state[(unsigned char)i]);
                    swap(state, i, j);
                }

                // prng
                int doru0 = 1, doru1 = 1, doru2 = 1, doru3 = 1;
                for (k = 0; k < rnglen; k++) {
                    i++;
                    j = byteadd0(j, state[(unsigned char)i]);
                    swap(state, i, j);
                    unsigned char output0 = state[(unsigned char)((state[(unsigned char)i]      +   state[(unsigned char) j     ]     ))];
                    unsigned char output1 = state[(unsigned char)((state[(unsigned char)i]>>8)  + ((state[(unsigned char)(j>>8 )])>>8 ))] >> 8;
                    unsigned char output2 = state[(unsigned char)((state[(unsigned char)i]>>16) + ((state[(unsigned char)(j>>16)])>>16))] >> 16;
                    unsigned char output3 = state[(unsigned char)((state[(unsigned char)i]>>24) + ((state[(unsigned char)(j>>24)])>>24))] >> 24;
                    if (output0 != rng[k]) doru0 = 0;
                    if (output1 != rng[k]) doru1 = 0;
                    if (output2 != rng[k]) doru2 = 0;
                    if (output3 != rng[k]) doru3 = 0;
                    if (!doru0 & !doru1 & !doru2 & !doru3) break;
                }

                // check
                if (doru0) printf("Found key: %c%c%c", key[0]&0xFF, key[1]&0xFF, (key[2]>> 0)&0xFF);
                if (doru1) printf("Found key: %c%c%c", key[0]&0xFF, key[1]&0xFF, (key[2]>> 8)&0xFF);
                if (doru2) printf("Found key: %c%c%c", key[0]&0xFF, key[1]&0xFF, (key[2]>>16)&0xFF);
                if (doru3) printf("Found key: %c%c%c", key[0]&0xFF, key[1]&0xFF, (key[2]>>24)&0xFF);

                if (key[2] == 0xfffefdfc) break;
                key[2] += 0x04040404;
            }
            if (key[1] == 0xffffffff) break;
            key[1] += 0x01010101;
        }
    }
    clock_gettime(1, &end);

    printf("\nDone.\n");
    double elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("Elapsed time: %f seconds\n", elapsed);
    double search_space = pow(2, keylen*8.0);
    double search_space_per_second = search_space / elapsed;
    double searched_bits = log2(search_space_per_second);
    printf("%.2f bits / second\n", searched_bits);
    
}