#include <bits/time.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>

unsigned long long state[256];
unsigned long long key[] = {0, 0, 0};
unsigned char rng[] = {144,226,185,161,192,43,68,20,36,108};
int drop = 256;

#define CARRY_MASK 0x01010100

void swap(unsigned long long *arr, unsigned char i, unsigned long long j) {
    unsigned long long tmp = arr[i];
    unsigned char j0 = j >>  0;
    unsigned char j1 = j >>  8;
    unsigned char j2 = j >> 16;
    unsigned char j3 = j >> 24;
    unsigned char j4 = j >> 32;
    unsigned char j5 = j >> 40;
    unsigned char j6 = j >> 48;
    unsigned char j7 = j >> 56;
    arr[i] = arr[j0] & 0x00000000000000FFULL |
             arr[j1] & 0x000000000000FF00ULL | 
             arr[j2] & 0x0000000000FF0000ULL | 
             arr[j3] & 0x00000000FF000000ULL |
             arr[j4] & 0x000000FF00000000ULL |
             arr[j5] & 0x0000FF0000000000ULL |
             arr[j6] & 0x00FF000000000000ULL |
             arr[j7] & 0xFF00000000000000ULL;
    arr[j0] = (arr[j0] & 0xFFFFFFFFFFFFFF00) | (tmp & 0x00000000000000FF);
    arr[j1] = (arr[j1] & 0xFFFFFFFFFFFF00FF) | (tmp & 0x000000000000FF00);
    arr[j2] = (arr[j2] & 0xFFFFFFFFFF00FFFF) | (tmp & 0x0000000000FF0000);
    arr[j3] = (arr[j3] & 0xFFFFFFFF00FFFFFF) | (tmp & 0x00000000FF000000);
    arr[j4] = (arr[j4] & 0xFFFFFF00FFFFFFFF) | (tmp & 0x000000FF00000000);
    arr[j5] = (arr[j5] & 0xFFFF00FFFFFFFFFF) | (tmp & 0x0000FF0000000000);
    arr[j6] = (arr[j6] & 0xFF00FFFFFFFFFFFF) | (tmp & 0x00FF000000000000);
    arr[j7] = (arr[j7] & 0x00FFFFFFFFFFFFFF) | (tmp & 0xFF00000000000000);
}


unsigned long long byteadd0(unsigned long long a, unsigned long long b) {
    return
        (((a&0x00FF00FF00FF00FFULL) + (b&0x00FF00FF00FF00FFULL)) & 0x00FF00FF00FF00FFULL) |
        (((a&0xFF00FF00FF00FF00ULL) + (b&0xFF00FF00FF00FF00ULL)) & 0xFF00FF00FF00FF00ULL);
}

unsigned long long byteadd03(unsigned long long a, unsigned long long b, unsigned long long c) {
    return
        (((a&0x00FF00FF00FF00FFULL) + (b&0x00FF00FF00FF00FFULL) + (c&0x00FF00FF00FF00FFULL)) & 0x00FF00FF00FF00FFULL) |
        (((a&0xFF00FF00FF00FF00ULL) + (b&0xFF00FF00FF00FF00ULL) + (c&0xFF00FF00FF00FF00ULL)) & 0xFF00FF00FF00FF00ULL);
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
        key[0] = key0 * 0x0101010101010101ULL;
        printf("\r%3d / 256   ", key0+1);
        fflush(stdout);
        key[1] = 0;
        while (1) {
            key[2] = 0x0706050403020100ULL;
            while (1) {
                unsigned long long i = 0, j = 0, k = 0;
                
                // state init
                for (i = 0; i < 256; i++) {
                    state[i] = i * 0x0101010101010101ULL;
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
                int doru4 = 1, doru5 = 1, doru6 = 1, doru7 = 1;
                for (k = 0; k < rnglen; k++) {
                    i++;
                    j = byteadd0(j, state[(unsigned char)i]);
                    swap(state, i, j);
                    unsigned char output0 = state[(unsigned char)((state[(unsigned char)i]      +   state[(unsigned char) j     ]     ))];
                    unsigned char output1 = state[(unsigned char)((state[(unsigned char)i]>>8)  + ((state[(unsigned char)(j>>8 )])>>8 ))] >> 8;
                    unsigned char output2 = state[(unsigned char)((state[(unsigned char)i]>>16) + ((state[(unsigned char)(j>>16)])>>16))] >> 16;
                    unsigned char output3 = state[(unsigned char)((state[(unsigned char)i]>>24) + ((state[(unsigned char)(j>>24)])>>24))] >> 24;
                    unsigned char output4 = state[(unsigned char)((state[(unsigned char)i]>>32) + ((state[(unsigned char)(j>>32)])>>32))] >> 32;
                    unsigned char output5 = state[(unsigned char)((state[(unsigned char)i]>>40) + ((state[(unsigned char)(j>>40)])>>40))] >> 40;
                    unsigned char output6 = state[(unsigned char)((state[(unsigned char)i]>>48) + ((state[(unsigned char)(j>>48)])>>48))] >> 48;
                    unsigned char output7 = state[(unsigned char)((state[(unsigned char)i]>>56) + ((state[(unsigned char)(j>>56)])>>56))] >> 56;
                    if (output0 != rng[k]) doru0 = 0;
                    if (output1 != rng[k]) doru1 = 0;
                    if (output2 != rng[k]) doru2 = 0;
                    if (output3 != rng[k]) doru3 = 0;
                    if (output4 != rng[k]) doru4 = 0;
                    if (output5 != rng[k]) doru5 = 0;
                    if (output6 != rng[k]) doru6 = 0;
                    if (output7 != rng[k]) doru7 = 0;
                    if (!doru0 && !doru1 && !doru2 && !doru3 && !doru4 && !doru5 && !doru6 && !doru7) break;
                }

                // check
                if (doru0) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>> 0));
                if (doru1) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>> 8));
                if (doru2) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>16));
                if (doru3) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>24));
                if (doru4) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>32));
                if (doru5) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>40));
                if (doru6) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>48));
                if (doru7) printf("Found key: %c%c%c", (unsigned char)key[0], (unsigned char)key[1], (unsigned char)(key[2]>>56));

                if (key[2] == 0xfffefdfcfbfaf9f8ULL) break;
                key[2] += 0x0808080808080808ULL;
            }
            if (key[1] == 0xffffffffffffffffULL) break;
            key[1] += 0x0101010101010101ULL;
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