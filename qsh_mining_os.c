#include <stdbool.h>
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdatomic.h>
#include <pthread.h>
#include <unistd.h>
#include <time.h>
#include <sys/sysinfo.h>
#include <openssl/evp.h>

typedef struct {
    uint64_t height;
    uint64_t balance;
    int difficulty;
    char prev_hash[65];
} ChainState;

static ChainState state = {
    1, 0, 5, "0000000000000000000000000000000000000000000000000000000000000000"
};

static atomic_bool block_found = false;
static atomic_uint_fast64_t winning_nonce = 0;
static atomic_uint_fast64_t total_hashes = 0;
static char winning_hash[65] = {0};
static pthread_mutex_t win_lock = PTHREAD_MUTEX_INITIALIZER;

typedef struct {
    int thread_id;
    int num_threads;
} WorkerArgs;

static void save_chain(void) {
    char path[256];
    snprintf(path, sizeof(path), "%s/.qsh_ledger.dat", getenv("HOME"));
    FILE *f = fopen(path, "wb");
    if (f) { fwrite(&state, sizeof(ChainState), 1, f); fclose(f); }
}

static void load_chain(void) {
    char path[256];
    snprintf(path, sizeof(path), "%s/.qsh_ledger.dat", getenv("HOME"));
    FILE *f = fopen(path, "rb");
    if (f) { fread(&state, sizeof(ChainState), 1, f); fclose(f); }
}

static void sha256_hex(const char *input, size_t len, char out_hex[65]) {
    unsigned char hash[32];
    unsigned int hlen = 0;
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    EVP_DigestInit_ex(ctx, EVP_sha256(), NULL);
    EVP_DigestUpdate(ctx, input, len);
    EVP_DigestFinal_ex(ctx, hash, &hlen);
    EVP_MD_CTX_free(ctx);
    for (unsigned int i = 0; i < hlen; i++) sprintf(out_hex + (i * 2), "%02x", hash[i]);
    out_hex[64] = '\0';
}

static void *miner_worker(void *arg) {
    WorkerArgs *w = (WorkerArgs *)arg;
    uint64_t nonce = (uint64_t)w->thread_id;
    uint64_t local_count = 0;
    char buf[256], hex[65];

    while (!atomic_load_explicit(&block_found, memory_order_relaxed)) {
        int len = snprintf(buf, sizeof(buf), "%s:%lu:%lu", state.prev_hash, state.height, nonce);
        sha256_hex(buf, (size_t)len, hex);
        local_count++;

        int match = 1;
        for (int i = 0; i < state.difficulty; i++) {
            if (hex[i] != '0') { match = 0; break; }
        }
        if (match) {
            pthread_mutex_lock(&win_lock);
            if (!atomic_load(&block_found)) {
                atomic_store(&winning_nonce, nonce);
                memcpy(winning_hash, hex, 65);
                atomic_store(&block_found, true);
            }
            pthread_mutex_unlock(&win_lock);
            break;
        }
        nonce += (uint64_t)w->num_threads;
    }
    atomic_fetch_add(&total_hashes, local_count);
    return NULL;
}

static void cmd_mine(int blocks) {
    int nthreads = (int)sysconf(_SC_NPROCESSORS_ONLN);
    if (nthreads < 1) nthreads = 1; if (nthreads > 16) nthreads = 16;
    printf("[QSH-MINER] Engaging %d threads (Difficulty: %d zeros | Reward: 50 QSH/block)\n", nthreads, state.difficulty);

    for (int b = 0; b < blocks; b++) {
        atomic_store(&block_found, false);
        atomic_store(&total_hashes, 0);

        struct timespec t0, t1;
        clock_gettime(CLOCK_MONOTONIC, &t0);

        pthread_t *threads = malloc(sizeof(pthread_t) * nthreads);
        WorkerArgs *args = malloc(sizeof(WorkerArgs) * nthreads);
        for (int i = 0; i < nthreads; i++) {
            args[i] = (WorkerArgs){ i, nthreads };
            pthread_create(&threads[i], NULL, miner_worker, &args[i]);
        }
        for (int i = 0; i < nthreads; i++) pthread_join(threads[i], NULL);
        free(threads); free(args);

        clock_gettime(CLOCK_MONOTONIC, &t1);
        double dt = (t1.tv_sec - t0.tv_sec) + (t1.tv_nsec - t0.tv_nsec) / 1e9;
        double mhs = (atomic_load(&total_hashes) / 1e6) / (dt > 0.0001 ? dt : 0.0001);

        state.balance += 50;
        printf("[BLOCK #%lu] Hash: %.16s... | Nonce: %lu | %.2f MH/s | Balance: %lu QSH\n",
               state.height, winning_hash, atomic_load(&winning_nonce), mhs, state.balance);

        memcpy(state.prev_hash, winning_hash, 65);
        state.height++;
        save_chain();
    }
}

static void cmd_sysinfo(void) {
    struct sysinfo info;
    sysinfo(&info);
    printf("=== QSH-MiningOS Hardware & Chain Telemetry ===\n");
    printf("OS Kernel   : QSH-MiningOS 1.0 (Isolated Linux Kernel)\n");
    printf("CPU Threads : %ld Active Cores\n", sysconf(_SC_NPROCESSORS_ONLN));
    printf("System RAM  : %lu MB Free / %lu MB Total\n", info.freeram / 1048576, info.totalram / 1048576);
    printf("Chain Height: Block #%lu (Difficulty: %d)\n", state.height - 1, state.difficulty);
    printf("Wallet Bal  : %lu QSH Virtual Credits\n", state.balance);
    printf("Tip Hash    : %s\n", state.prev_hash);
}

int main(void) {
    load_chain();
    printf("\033[1;36m==============================================================\n");
    printf("  QSH-MiningOS v1.0 | Pure-C Multi-Core Mining & Quantum Shell\n");
    printf("  Type 'help' for mining, difficulty, wallet, & OS commands.\n");
    printf("==============================================================\033[0m\n");

    char line[256];
    while (1) {
        printf("\033[1;32m[QSH-MiningOS | Bal: %lu QSH]>\033[0m ", state.balance);
        fflush(stdout);
        if (!fgets(line, sizeof(line), stdin)) break;
        line[strcspn(line, "\r\n")] = 0;

        if (strcmp(line, "help") == 0) {
            printf("Commands:\n"
                   "  mine [N]      - Mine N blocks across all CPU cores (default: 3)\n"
                   "  diff [3-7]    - Set Proof-of-Work leading zero difficulty\n"
                   "  status        - Show hardware telemetry, tip hash, & QSH balance\n"
                   "  shell         - Drop into standard Ubuntu bash shell\n"
                   "  exit          - Shutdown QSH-MiningOS session\n");
        } else if (strncmp(line, "mine", 4) == 0) {
            int n = (strlen(line) > 5) ? atoi(line + 5) : 3;
            cmd_mine(n > 0 ? n : 3);
        } else if (strncmp(line, "diff", 4) == 0) {
            int d = (strlen(line) > 5) ? atoi(line + 5) : 5;
            if (d >= 3 && d <= 7) { state.difficulty = d; save_chain(); printf("[*] Difficulty set to %d zeros.\n", d); }
        } else if (strcmp(line, "status") == 0) {
            cmd_sysinfo();
        } else if (strcmp(line, "shell") == 0) {
            system("/bin/bash");
        } else if (strcmp(line, "exit") == 0) {
            break;
        }
    }
    return 0;
}
