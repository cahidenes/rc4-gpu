#include <bits/time.h>
#include <stdio.h>
#include <time.h>
#include <math.h>
#include <immintrin.h>

__m256i state[256];
__m256i key[3];
unsigned char rng[] = {144,226,185,161,192,43,68,20,36,108};
int drop = 256;

void swap(__m256i *arr, unsigned char i, __m256i j) {
    unsigned char js[32];
    _mm256_storeu_si256((__m256i*)js, j);

    __m256i tmp = state[i];
    state[i] = _mm256_set_epi8(
        ((unsigned char*)&state[js[31]])[31],
        ((unsigned char*)&state[js[30]])[30],
        ((unsigned char*)&state[js[29]])[29],
        ((unsigned char*)&state[js[28]])[28],
        ((unsigned char*)&state[js[27]])[27],
        ((unsigned char*)&state[js[26]])[26],
        ((unsigned char*)&state[js[25]])[25],
        ((unsigned char*)&state[js[24]])[24],
        ((unsigned char*)&state[js[23]])[23],
        ((unsigned char*)&state[js[22]])[22],
        ((unsigned char*)&state[js[21]])[21],
        ((unsigned char*)&state[js[20]])[20],
        ((unsigned char*)&state[js[19]])[19],
        ((unsigned char*)&state[js[18]])[18],
        ((unsigned char*)&state[js[17]])[17],
        ((unsigned char*)&state[js[16]])[16],
        ((unsigned char*)&state[js[15]])[15],
        ((unsigned char*)&state[js[14]])[14],
        ((unsigned char*)&state[js[13]])[13],
        ((unsigned char*)&state[js[12]])[12],
        ((unsigned char*)&state[js[11]])[11],
        ((unsigned char*)&state[js[10]])[10],
        ((unsigned char*)&state[js[9]])[9],
        ((unsigned char*)&state[js[8]])[8],
        ((unsigned char*)&state[js[7]])[7],
        ((unsigned char*)&state[js[6]])[6],
        ((unsigned char*)&state[js[5]])[5],
        ((unsigned char*)&state[js[4]])[4],
        ((unsigned char*)&state[js[3]])[3],
        ((unsigned char*)&state[js[2]])[2],
        ((unsigned char*)&state[js[1]])[1],
        ((unsigned char*)&state[js[0]])[0]
    );
    for (int k = 0; k < 32; k++) {
        ((unsigned char*)&state[js[k]])[k] = ((unsigned char*)&tmp)[k];
    }
}

__m256i byteadd(__m256i a, __m256i b) {
    return _mm256_add_epi8(a, b);
}

__m256i byteadd3(__m256i a, __m256i b, __m256i c) {
    return _mm256_add_epi8(_mm256_add_epi8(a, b), c);
}

int main() {
    unsigned int keylen = sizeof(key) / sizeof(key[0]);
    unsigned int rnglen = sizeof(rng) / sizeof(rng[0]);
    printf("Keylength: %d\n", keylen);
    printf("Rnglength: %d\n", rnglen);

    struct timespec start, end;
    clock_gettime(1, &start);

    for (int key0 = 0; key0 < 256; key0++) {
        key[0] = _mm256_set1_epi8(key0);
        printf("\r%3d / 256   ", key0+1);
        fflush(stdout);
        for (int key1 = 0; key1 < 256; key1++) {
            key[1] = _mm256_set1_epi8(key1);
            for (int key2 = 0; key2 < 256; key2 += 32) {
                key[2] = _mm256_set_epi8(
                    key2+31, key2+30, key2+29, key2+28,
                    key2+27, key2+26, key2+25, key2+24,
                    key2+23, key2+22, key2+21, key2+20,
                    key2+19, key2+18, key2+17, key2+16,
                    key2+15, key2+14, key2+13, key2+12,
                    key2+11, key2+10, key2+9,  key2+8,
                    key2+7,  key2+6,  key2+5,  key2+4,
                    key2+3,  key2+2,  key2+1,  key2+0
                );
                unsigned int i = 0, k = 0;
                __m256i j = _mm256_setzero_si256();
                
                // state init
                for (i = 0; i < 256; i++) {
                    state[i] = _mm256_set1_epi8(i);
                }

                // key schedule
                for (i = 0; i < 256; i++) {
                    j = byteadd3(j, state[i], key[i % keylen]);
                    swap(state, i, j);
                }

                // drop
                i = 0;
                j = _mm256_setzero_si256();
                k = 0;
                for (int _ = 0; _ < drop; _++) {
                    i++;
                    j = byteadd(j, state[(unsigned char)i]);
                    swap(state, i, j);
                }

                // prng
                unsigned int doru = -1;
                for (k = 0; k < rnglen; k++) {
                    i++;
                    j = byteadd(j, state[(unsigned char)i]);
                    swap(state, i, j);
                    unsigned char si[32], js[32];
                    _mm256_storeu_si256((__m256i*)si, state[(unsigned char)i]);
                    _mm256_storeu_si256((__m256i*)js, j);
                    for (int l = 0; l < 32; l++) {
                        unsigned char first_lookup = si[l];
                        unsigned char second_lookup = ((unsigned char*)&state[js[l]])[l];
                        unsigned char output = ((unsigned char*)&state[(unsigned char)(first_lookup + second_lookup)])[l];
                        doru &= ~((unsigned int)(output != rng[k]) << l);
                    }
                    if (!doru) break;
                }

                // check
                if (doru)
                    printf("Found key: %c%c%c", (unsigned char)key0, (unsigned char)key1, key2 + __builtin_ctz(doru));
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