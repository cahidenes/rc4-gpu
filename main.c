#include <bits/time.h>
#include <stdio.h>
#include <time.h>
#include <math.h>

int state[256];
int key[] = {0, 0, 0};
int rng[] = {0xEB, 0x9F, 0x77, 0x81, 0xB7, 0x34, 0xCA, 0x72, 0xA7, 0x19};
int drop = 256;

void swap(int *arr, int i, int j) {
    int tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
}

int main() {
    int keylen = sizeof(key) / sizeof(key[0]);
    int rnglen = sizeof(rng) / sizeof(rng[0]);
    printf("Keylength: %d\n", keylen);
    printf("Rnglength: %d\n", rnglen);

    struct timespec start, end;
    clock_gettime(1, &start);

    for (key[0] = 0; key[0] < 256; key[0]++) {
        printf("\r%3d / 256   ", key[0]+1);
        fflush(stdout);
        for (key[1] = 0; key[1] < 256; key[1]++) {
            for (key[2] = 0; key[2] < 256; key[2]++) {

                int i = 0, j = 0;
                
                // state init
                for (i = 0; i < 256; i++) {
                    state[i] = i;
                }

                // key schedule
                for (i = 0; i < 256; i++) {
                    j += state[i] + key[i % keylen];
                    j = j % 256;
                    swap(state, i, j);
                }

                // prng
                i = 0;
                j = 0;
                int k = 0;
                for (int _ = 0; _ < drop; _++) {
                    i = (i + 1) % 256;
                    j = (j + state[i]) % 256;
                    swap(state, i, j);
                }
                for (k = 0; k < rnglen; k++) {
                    i = (i + 1) % 256;
                    j = (j + state[i]) % 256;
                    swap(state, i, j);
                    int output = state[(state[i] + state[j]) % 256];
                    if (output != rng[k]) break;
                }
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
    printf("%f bits / second\n", searched_bits);
    
}