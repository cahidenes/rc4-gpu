#include <bits/time.h>
#include <stdio.h>
#include <time.h>
#include <math.h>
#include <pthread.h>

#define KEYLEN 4
#define RNGLEN 10
#define THREAD_COUNT 20

unsigned int const rng[] = {183,55,65,237,109,173,34,91,124,58};
const int drop = 256;

unsigned work_index = 0;
pthread_mutex_t work_index_lock = PTHREAD_MUTEX_INITIALIZER;


void swap(unsigned int *arr, unsigned char i, unsigned char j) {
    unsigned int tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
}

void *worker() {
    while (1) {
        if (work_index == 256) return NULL;
        pthread_mutex_lock(&work_index_lock);
        unsigned int key[] = {work_index, 0, 0, 0};
        work_index++;
        printf("\r%3d / 256   ", work_index);
        fflush(stdout);
        pthread_mutex_unlock(&work_index_lock);

        unsigned int state[256];
        for (key[1] = 0; key[1] < 256; key[1]++) {
            for (key[2] = 0; key[2] < 256; key[2]++) {
                for (key[3] = 0; key[3] < 256; key[3]++) {

                    unsigned int i = 0, j = 0, k = 0;
                    
                    // state init
                    for (i = 0; i < 256; i++) {
                        state[i] = i;
                    }

                    // key schedule
                    for (i = 0; i < 256; i++) {
                        j += state[i] + key[i % KEYLEN];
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
                    for (k = 0; k < RNGLEN; k++) {
                        i++;
                        j += state[(unsigned char)i];
                        swap(state, i, j);
                        unsigned int output = state[(unsigned char)((state[(unsigned char)i] + state[(unsigned char)j]))];
                        if (output != rng[k]) break;
                    }

                    // check
                    if (k == RNGLEN) {
                        printf("Found key: %c%c%c", key[0], key[1], key[2]);
                    }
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