#include <bits/time.h>
#include <stdio.h>
#include <time.h>
#include <math.h>
#include <pthread.h>
#include <immintrin.h>

typedef unsigned char uchar;

#define KEYLEN 4
#define RNGLEN 10
#define THREAD_COUNT 20

typedef unsigned char uchar;

uchar rng[] = {190,170,77,69,233,83,34,153,156,53};
int drop = 256;

unsigned int work_index = 0;
pthread_mutex_t work_index_lock = PTHREAD_MUTEX_INITIALIZER;

void swap(__m256i *arr, uchar i, __m256i j) {
    uchar js[32];
    _mm256_storeu_si256((__m256i*)js, j);

    __m256i tmp = arr[i];
    arr[i] = _mm256_set_epi8(
        ((uchar*)&arr[js[31]])[31],
        ((uchar*)&arr[js[30]])[30],
        ((uchar*)&arr[js[29]])[29],
        ((uchar*)&arr[js[28]])[28],
        ((uchar*)&arr[js[27]])[27],
        ((uchar*)&arr[js[26]])[26],
        ((uchar*)&arr[js[25]])[25],
        ((uchar*)&arr[js[24]])[24],
        ((uchar*)&arr[js[23]])[23],
        ((uchar*)&arr[js[22]])[22],
        ((uchar*)&arr[js[21]])[21],
        ((uchar*)&arr[js[20]])[20],
        ((uchar*)&arr[js[19]])[19],
        ((uchar*)&arr[js[18]])[18],
        ((uchar*)&arr[js[17]])[17],
        ((uchar*)&arr[js[16]])[16],
        ((uchar*)&arr[js[15]])[15],
        ((uchar*)&arr[js[14]])[14],
        ((uchar*)&arr[js[13]])[13],
        ((uchar*)&arr[js[12]])[12],
        ((uchar*)&arr[js[11]])[11],
        ((uchar*)&arr[js[10]])[10],
        ((uchar*)&arr[js[9]])[9],
        ((uchar*)&arr[js[8]])[8],
        ((uchar*)&arr[js[7]])[7],
        ((uchar*)&arr[js[6]])[6],
        ((uchar*)&arr[js[5]])[5],
        ((uchar*)&arr[js[4]])[4],
        ((uchar*)&arr[js[3]])[3],
        ((uchar*)&arr[js[2]])[2],
        ((uchar*)&arr[js[1]])[1],
        ((uchar*)&arr[js[0]])[0]
    );
    for (int k = 0; k < 32; k++) {
        ((uchar*)&arr[js[k]])[k] = ((uchar*)&tmp)[k];
    }
}

__m256i byteadd(__m256i a, __m256i b) {
    return _mm256_add_epi8(a, b);
}

__m256i byteadd3(__m256i a, __m256i b, __m256i c) {
    return _mm256_add_epi8(_mm256_add_epi8(a, b), c);
}


void *worker() {
    while (1) {
        if (work_index == 256) return NULL;
        pthread_mutex_lock(&work_index_lock);
        work_index++;
        printf("\r%3d / 256   ", work_index);
        fflush(stdout);
        pthread_mutex_unlock(&work_index_lock);

        __m256i state[256];
        __m256i key[4];

        int key0 = work_index;
        key[0] = _mm256_set1_epi8(key0);
        for (int key1 = 0; key1 < 256; key1++) {
            key[1] = _mm256_set1_epi8(key1);
            for (int key2 = 0; key2 < 256; key2++) {
                key[2] = _mm256_set1_epi8(key2);
                for (int key3 = 0; key3 < 256; key3 += 32) {
                    key[3] = _mm256_set_epi8(
                        key3+31, key3+30, key3+29, key3+28,
                        key3+27, key3+26, key3+25, key3+24,
                        key3+23, key3+22, key3+21, key3+20,
                        key3+19, key3+18, key3+17, key3+16,
                        key3+15, key3+14, key3+13, key3+12,
                        key3+11, key3+10, key3+9,  key3+8,
                        key3+7,  key3+6,  key3+5,  key3+4,
                        key3+3,  key3+2,  key3+1,  key3+0
                    );
                    unsigned int i = 0, k = 0;
                    __m256i j = _mm256_setzero_si256();
                    
                    // state init
                    for (i = 0; i < 256; i++) {
                        state[i] = _mm256_set1_epi8(i);
                    }

                    // key schedule
                    for (i = 0; i < 256; i++) {
                        j = byteadd3(j, state[i], key[i & 3]);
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
                    for (k = 0; k < RNGLEN; k++) {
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
                        printf("Found key: %c%c%c%c", (uchar)key0, (uchar)key1, (uchar)key2, key3 + __builtin_ctz(doru));
                }
            }
        }

    }
}

int main() {
    printf("Keylength: %d\n", KEYLEN);
    printf("Rnglength: %d\n", RNGLEN);

    struct timespec start, end;
    clock_gettime(1, &start);

    pthread_t threads[THREAD_COUNT];
    for (int i = 0; i < THREAD_COUNT; i++) {
        pthread_create(&threads[i], NULL, worker, NULL);
    }

    for (int i = 0; i < THREAD_COUNT; i++) {
        pthread_join(threads[i], NULL);
    }

    clock_gettime(1, &end);

    printf("\nDone.\n");
    double elapsed = (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9;
    printf("Elapsed time: %f seconds\n", elapsed);
    double search_space = pow(2, KEYLEN*8.0);
    double search_space_per_second = search_space / elapsed;
    double searched_bits = log2(search_space_per_second);
    printf("%.2f bits / second\n", searched_bits);
    
}