#include <bits/time.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>

unsigned int state[256];
unsigned int key[] = {0, 0, 0};
unsigned int rng[] = {144,226,185,161,192,43,68,20,36,108};
int drop = 256;

#define CARRY_MASK 0x01010100

void swap(unsigned int *arr, unsigned char i, unsigned char j) {
    unsigned int tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
}


unsigned int byteadd0(unsigned int a, unsigned int b) {
    return
        (((a&0xFF00FF) + (b&0xFF00FF)) & 0xFF00FF) |
        (((a&0xFF00FF00) + (b&0xFF00FF00)) & 0xFF00FF00);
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

#define testsize 500000000

int alar[testsize];
int bler[testsize];
void byteslice() {
    unsigned int a, b, c;
    struct timespec start, end;

    for (int i = 0; i < testsize; i++) {
        alar[i] = rand();
        bler[i] = rand();
    }

    unsigned int sum = 0;
    clock_gettime(1, &start);
    for (int i = 0; i < testsize; i++) {
        sum += byteadd0(alar[i], bler[i]);
    }
    printf("Sum: %d\n", sum);
    clock_gettime(1, &end);
    double elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("byteadd0 Elapsed time: %f seconds\n", elapsed);

    sum = 0;
    clock_gettime(1, &start);
    for (int i = 0; i < testsize; i++) {
        sum += byteadd2(alar[i], bler[i]);
    }
    printf("Sum: %d\n", sum);
    clock_gettime(1, &end);
    elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("byteadd1 Elapsed time: %f seconds\n", elapsed);

    sum = 0;
    clock_gettime(1, &start);
    for (int i = 0; i < testsize; i++) {
        sum += byteadd2(alar[i], bler[i]);
    }
    printf("Sum: %d\n", sum);
    clock_gettime(1, &end);
    elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("byteadd2 Elapsed time: %f seconds\n", elapsed);

    sum = 0;
    clock_gettime(1, &start);
    for (int i = 0; i < testsize; i++) {
        sum += byteadd3(alar[i], bler[i]);
    }
    printf("Sum: %d\n", sum);
    clock_gettime(1, &end);
    elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("byteadd3 Elapsed time: %f seconds\n", elapsed);
}

int main() {
    srand(time(0));
    byteslice();
    return 0;
    unsigned int keylen = sizeof(key) / sizeof(key[0]);
    unsigned int rnglen = sizeof(rng) / sizeof(rng[0]);
    printf("Keylength: %d\n", keylen);
    printf("Rnglength: %d\n", rnglen);

    struct timespec start, end;
    clock_gettime(1, &start);

    for (key[0] = 0; key[0] < 256; key[0]++) {
        printf("\r%3d / 256   ", key[0]+1);
        fflush(stdout);
        for (key[1] = 0; key[1] < 256; key[1]++) {
            for (key[2] = 0; key[2] < 256; key[2]++) {

                unsigned int i = 0, j = 0, k = 0;
                
                // state init
                for (i = 0; i < 256; i++) {
                    state[i] = i;
                }

                // key schedule
                for (i = 0; i < 256; i++) {
                    j += state[i] + key[i % keylen];
                    swap(state, i, j);
                }

                // drop
                i = 0;
                j = 0;
                k = 0;
                for (int _ = 0; _ < drop; _++) {
                    i++;
                    j += state[(unsigned char)i];
                    swap(state, i, j);
                }

                // prng
                for (k = 0; k < rnglen; k++) {
                    i++;
                    j += state[(unsigned char)i];
                    swap(state, i, j);
                    unsigned int output = state[(unsigned char)((state[(unsigned char)i] + state[(unsigned char)j]))];
                    if (output != rng[k]) break;
                }

                // check
                if (k == rnglen) {
                    printf("Found key: %c%c%c", key[0], key[1], key[2]);
                }
            }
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