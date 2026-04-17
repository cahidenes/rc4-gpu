#include <bits/time.h>
#include <stdio.h>
#include <time.h>
#include <math.h>
#include <immintrin.h>

typedef unsigned char uchar;

__m256i state[256];
__m256i key[3];
uchar rng[] = {144,226,185,161,192,43,68,20,36,108};
int drop = 256;


void swap(__m256i *arr, uchar i, __m256i j) {
    uchar js[32];
    _mm256_storeu_si256((__m256i*)js, j);

    __m256i tmp = state[i];
    state[i] = _mm256_set_epi8(
        ((uchar*)&state[js[31]])[31],
        ((uchar*)&state[js[30]])[30],
        ((uchar*)&state[js[29]])[29],
        ((uchar*)&state[js[28]])[28],
        ((uchar*)&state[js[27]])[27],
        ((uchar*)&state[js[26]])[26],
        ((uchar*)&state[js[25]])[25],
        ((uchar*)&state[js[24]])[24],
        ((uchar*)&state[js[23]])[23],
        ((uchar*)&state[js[22]])[22],
        ((uchar*)&state[js[21]])[21],
        ((uchar*)&state[js[20]])[20],
        ((uchar*)&state[js[19]])[19],
        ((uchar*)&state[js[18]])[18],
        ((uchar*)&state[js[17]])[17],
        ((uchar*)&state[js[16]])[16],
        ((uchar*)&state[js[15]])[15],
        ((uchar*)&state[js[14]])[14],
        ((uchar*)&state[js[13]])[13],
        ((uchar*)&state[js[12]])[12],
        ((uchar*)&state[js[11]])[11],
        ((uchar*)&state[js[10]])[10],
        ((uchar*)&state[js[9]])[9],
        ((uchar*)&state[js[8]])[8],
        ((uchar*)&state[js[7]])[7],
        ((uchar*)&state[js[6]])[6],
        ((uchar*)&state[js[5]])[5],
        ((uchar*)&state[js[4]])[4],
        ((uchar*)&state[js[3]])[3],
        ((uchar*)&state[js[2]])[2],
        ((uchar*)&state[js[1]])[1],
        ((uchar*)&state[js[0]])[0]
    );
    for (int k = 0; k < 32; k++) {
        ((uchar*)&state[js[k]])[k] = ((uchar*)&tmp)[k];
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
                    j = byteadd(j, state[(uchar)i]);
                    swap(state, i, j);
                }

                // prng
                unsigned int doru = -1;
                for (k = 0; k < rnglen; k++) {
                    i++;
                    j = byteadd(j, state[(uchar)i]);
                    swap(state, i, j);
                    uchar si[32], js[32];
                    _mm256_storeu_si256((__m256i*)si, state[(uchar)i]);
                    _mm256_storeu_si256((__m256i*)js, j);
                    for (int l = 0; l < 32; l++) {
                        uchar first_lookup = si[l];
                        uchar second_lookup = ((uchar*)&state[js[l]])[l];
                        uchar output = ((uchar*)&state[(uchar)(first_lookup + second_lookup)])[l];
                        doru &= ~((unsigned int)(output != rng[k]) << l);
                    }
                    if (!doru) break;
                }

                // check
                if (doru)
                    printf("Found key: %c%c%c", (uchar)key0, (uchar)key1, key2 + __builtin_ctz(doru));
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