#include <iostream>
#include <iomanip>
#include <sstream>
#include <string>
#include <cstdint>
#include <chrono>
#include <cuda_runtime.h>
#include <openssl/sha.h>

using namespace std;

// ==========================================
// 1. MINING CONFIGURATION
// ==========================================
static const char HOST_HEADER[] = "PDC2026-PARALLEL-MINING";
static const int HEADER_LEN = 23; // strlen("PDC2026-PARALLEL-MINING")
static const uint64_t MAX_NONCE = 4294967295ULL;

__constant__ char DEV_HEADER[24];
__constant__ uint32_t DEV_K[64] = {
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};

// Error checking macro
#define CUDA_CHECK(call) do { \
    cudaError_t err = (call); \
    if (err != cudaSuccess) { \
        cerr << "CUDA Error: " << cudaGetErrorString(err) << " at line " << __LINE__ << endl; \
        exit(EXIT_FAILURE); \
    } \
} while(0)

// ==========================================
// 2. DEVICE SHA-256 & DIFFICULTY CHECK
// ==========================================
__device__ __forceinline__ uint32_t rotr(uint32_t x, uint32_t n) {
    return (x >> n) | (x << (32 - n));
}

// Computes SHA-256 for the fixed 31-byte message: HEADER (23B) + 8-char lowercase hex nonce
__device__ void sha256_nonce(uint32_t nonce, uint8_t digest[32]) {
    uint8_t block[64];

    // Copy header (23 bytes)
    #pragma unroll
    for (int i = 0; i < 23; i++) {
        block[i] = static_cast<uint8_t>(DEV_HEADER[i]);
    }

    // Format nonce as 8 lowercase hex characters (big-endian nibble order)
    const char hexChars[] = "0123456789abcdef";
    #pragma unroll
    for (int i = 0; i < 8; i++) {
        uint32_t shift = (7 - i) * 4;
        block[23 + i] = static_cast<uint8_t>(hexChars[(nonce >> shift) & 0xF]);
    }

    // SHA-256 padding for 31-byte (248-bit) message
    block[31] = 0x80;
    #pragma unroll
    for (int i = 32; i < 62; i++) {
        block[i] = 0;
    }
    block[62] = 0x00;
    block[63] = 0xF8; // 31 * 8 = 248 bits

    uint32_t w[64];
    #pragma unroll
    for (int i = 0; i < 16; i++) {
        w[i] = (static_cast<uint32_t>(block[i * 4]) << 24) |
               (static_cast<uint32_t>(block[i * 4 + 1]) << 16) |
               (static_cast<uint32_t>(block[i * 4 + 2]) << 8) |
               (static_cast<uint32_t>(block[i * 4 + 3]));
    }
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }

    uint32_t a = 0x6a09e667, b = 0xbb67ae85, c = 0x3c6ef372, d = 0xa54ff53a;
    uint32_t e = 0x510e527f, f = 0x9b05688c, g = 0x1f83d9ab, h = 0x5be0cd19;

    for (int i = 0; i < 64; i++) {
        uint32_t S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t temp1 = h + S1 + ch + DEV_K[i] + w[i];
        uint32_t S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t temp2 = S0 + maj;

        h = g; g = f; f = e; e = d + temp1;
        d = c; c = b; b = a; a = temp1 + temp2;
    }

    uint32_t state[8] = {
        0x6a09e667 + a, 0xbb67ae85 + b, 0x3c6ef372 + c, 0xa54ff53a + d,
        0x510e527f + e, 0x9b05688c + f, 0x1f83d9ab + g, 0x5be0cd19 + h
    };

    #pragma unroll
    for (int i = 0; i < 8; i++) {
        digest[i * 4]     = static_cast<uint8_t>((state[i] >> 24) & 0xFF);
        digest[i * 4 + 1] = static_cast<uint8_t>((state[i] >> 16) & 0xFF);
        digest[i * 4 + 2] = static_cast<uint8_t>((state[i] >> 8) & 0xFF);
        digest[i * 4 + 3] = static_cast<uint8_t>(state[i] & 0xFF);
    }
}

__device__ __forceinline__ bool meetsDifficultyDev(const uint8_t digest[32], unsigned int difficulty) {
    unsigned int fullBytes = difficulty / 8;
    for (unsigned int i = 0; i < fullBytes; i++) {
        if (digest[i] != 0) return false;
    }
    unsigned int remainingBits = difficulty % 8;
    if (remainingBits > 0) {
        uint8_t mask = static_cast<uint8_t>(0xFF << (8 - remainingBits));
        if ((digest[fullBytes] & mask) != 0) return false;
    }
    return true;
}

// ==========================================
// 3. CUDA KERNELS
// ==========================================

// Mining kernel: searches [0, searchLimit] using grid-stride loop and stops
// checking candidates strictly greater than the current smallest found nonce.
__global__ void mineKernel(uint64_t searchLimit, unsigned int difficulty, unsigned int* d_found, unsigned int* d_bestNonce) {
    uint64_t idx = static_cast<uint64_t>(blockIdx.x) * blockDim.x + threadIdx.x;
    uint64_t stride = static_cast<uint64_t>(gridDim.x) * blockDim.x;
    uint8_t digest[32];

    for (uint64_t nonce = idx; nonce < searchLimit; nonce += stride) {
        // Early prune: if another thread already found a smaller nonce, skip
        if (atomicAdd(d_found, 0) && nonce >= static_cast<uint64_t>(atomicAdd(d_bestNonce, 0))) {
            break;
        }
        sha256_nonce(static_cast<uint32_t>(nonce), digest);
        if (meetsDifficultyDev(digest, difficulty)) {
            atomicMin(d_bestNonce, static_cast<unsigned int>(nonce));
            atomicExch(d_found, 1);
            break;
        }
    }
}

// Fixed-workload kernel: hashes EVERY candidate in [0, workloadSize) exactly once.
__global__ void fixedWorkloadKernel(uint64_t workloadSize, unsigned int difficulty, unsigned int* d_found, unsigned int* d_bestNonce) {
    uint64_t idx = static_cast<uint64_t>(blockIdx.x) * blockDim.x + threadIdx.x;
    uint64_t stride = static_cast<uint64_t>(gridDim.x) * blockDim.x;
    uint8_t digest[32];

    for (uint64_t nonce = idx; nonce < workloadSize; nonce += stride) {
        sha256_nonce(static_cast<uint32_t>(nonce), digest);
        if (meetsDifficultyDev(digest, difficulty)) {
            atomicMin(d_bestNonce, static_cast<unsigned int>(nonce));
            atomicExch(d_found, 1);
        }
    }
}

// ==========================================
// 4. HOST HELPERS & INDEPENDENT VERIFICATION
// ==========================================
string formatNonceHost(uint32_t nonce) {
    stringstream ss;
    ss << hex << nouppercase << setfill('0') << setw(8) << nonce;
    return ss.str();
}

string calculateSHA256Host(const string& input) {
    unsigned char hash[SHA256_DIGEST_LENGTH];
    SHA256(reinterpret_cast<const unsigned char*>(input.data()), input.size(), hash);
    stringstream ss;
    for (int i = 0; i < SHA256_DIGEST_LENGTH; i++) {
        ss << hex << nouppercase << setfill('0') << setw(2) << static_cast<unsigned int>(hash[i]);
    }
    return ss.str();
}

bool verifyDigestHost(const string& digest, unsigned int difficulty) {
    unsigned char hash[SHA256_DIGEST_LENGTH];
    for (int i = 0; i < SHA256_DIGEST_LENGTH; i++) {
        hash[i] = static_cast<unsigned char>(stoul(digest.substr(i * 2, 2), nullptr, 16));
    }
    unsigned int fullBytes = difficulty / 8;
    for (unsigned int i = 0; i < fullBytes; i++) {
        if (hash[i] != 0) return false;
    }
    unsigned int remainingBits = difficulty % 8;
    if (remainingBits > 0) {
        unsigned char mask = static_cast<unsigned char>(0xFF << (8 - remainingBits));
        if ((hash[fullBytes] & mask) != 0) return false;
    }
    return true;
}

// ==========================================
// 5. RUNNERS
// ==========================================
void runCUDA(const string& mode, unsigned int difficulty, unsigned int blockSize, unsigned int exponent) {
    CUDA_CHECK(cudaMemcpyToSymbol(DEV_HEADER, HOST_HEADER, HEADER_LEN + 1));

    unsigned int* d_found = nullptr;
    unsigned int* d_bestNonce = nullptr;
    unsigned int h_found = 0;
    unsigned int h_bestNonce = 0xFFFFFFFFU;

    // Grid sizing: saturate the GPU (e.g., 16 blocks per SM on Tesla T4 = 640 blocks baseline,
    // scaled cleanly for fixed workload if smaller)
    cudaDeviceProp prop;
    CUDA_CHECK(cudaGetDeviceProperties(&prop, 0));
    uint64_t workloadSize = (mode == "fixed") ? (1ULL << exponent) : (MAX_NONCE + 1ULL);
    int numBlocks = prop.multiProcessorCount * 16; // 640 blocks on Tesla T4 (40 SMs)
    if (mode == "fixed") {
        uint64_t neededBlocks = (workloadSize + blockSize - 1) / blockSize;
        if (neededBlocks < static_cast<uint64_t>(numBlocks)) {
            numBlocks = static_cast<int>(neededBlocks);
        }
    }
    uint64_t totalThreads = static_cast<uint64_t>(numBlocks) * blockSize;

    // End-to-end host timer start
    auto e2eStart = chrono::steady_clock::now();

    CUDA_CHECK(cudaMalloc(&d_found, sizeof(unsigned int)));
    CUDA_CHECK(cudaMalloc(&d_bestNonce, sizeof(unsigned int)));
    CUDA_CHECK(cudaMemcpy(d_found, &h_found, sizeof(unsigned int), cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_bestNonce, &h_bestNonce, sizeof(unsigned int), cudaMemcpyHostToDevice));

    cudaEvent_t kStart, kStop;
    CUDA_CHECK(cudaEventCreate(&kStart));
    CUDA_CHECK(cudaEventCreate(&kStop));

    CUDA_CHECK(cudaEventRecord(kStart));
    if (mode == "mine") {
        mineKernel<<<numBlocks, blockSize>>>(workloadSize, difficulty, d_found, d_bestNonce);
    } else {
        fixedWorkloadKernel<<<numBlocks, blockSize>>>(workloadSize, difficulty, d_found, d_bestNonce);
    }
    CUDA_CHECK(cudaEventRecord(kStop));
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaEventSynchronize(kStop));

    float kernelMs = 0.0f;
    CUDA_CHECK(cudaEventElapsedTime(&kernelMs, kStart, kStop));

    CUDA_CHECK(cudaMemcpy(&h_found, d_found, sizeof(unsigned int), cudaMemcpyDeviceToHost));
    CUDA_CHECK(cudaMemcpy(&h_bestNonce, d_bestNonce, sizeof(unsigned int), cudaMemcpyDeviceToHost));

    CUDA_CHECK(cudaEventDestroy(kStart));
    CUDA_CHECK(cudaEventDestroy(kStop));
    CUDA_CHECK(cudaFree(d_found));
    CUDA_CHECK(cudaFree(d_bestNonce));

    // End-to-end host timer stop
    auto e2eEnd = chrono::steady_clock::now();
    double e2eMs = chrono::duration<double, milli>(e2eEnd - e2eStart).count();

    // Independent CPU Verification
    string verifiedDigest = "";
    bool verified = false;
    if (h_found) {
        string input = string(HOST_HEADER) + formatNonceHost(h_bestNonce);
        verifiedDigest = calculateSHA256Host(input);
        verified = verifyDigestHost(verifiedDigest, difficulty);
    }

    // Attempts calculation:
    // - fixed mode: exact workloadSize
    // - mine mode: lower-bound estimate is bestNonce + 1 (note: parallel threads may hash slightly more)
    uint64_t attempts = (mode == "fixed") ? workloadSize : (h_found ? static_cast<uint64_t>(h_bestNonce) + 1ULL : workloadSize);
    double kernelThroughputMHS = (attempts / (kernelMs / 1000.0)) / 1e6;
    double e2eThroughputMHS = (attempts / (e2eMs / 1000.0)) / 1e6;

    cout << "\n========== CUDA " << (mode == "mine" ? "MINING" : "FIXED-WORKLOAD") << " ==========\n";
    cout << "GPU: " << prop.name << " (CC " << prop.major << "." << prop.minor << ")\n";
    cout << "Block size: " << blockSize << " | Grid blocks: " << numBlocks << " | Total threads: " << totalThreads << "\n";
    cout << "Difficulty: " << difficulty << " leading zero bits\n";
    if (mode == "fixed") {
        cout << "Workload: FW-" << exponent << " (" << workloadSize << " hashes)\n";
    }
    if (h_found) {
        cout << "Smallest valid nonce (decimal): " << h_bestNonce << "\n";
        cout << "Smallest valid nonce (hex): " << formatNonceHost(h_bestNonce) << "\n";
        cout << "SHA-256 digest (CPU verified): " << verifiedDigest << "\n";
        cout << "CPU Verification: " << (verified ? "PASS" : "FAIL") << "\n";
    } else {
        cout << "No valid nonce found in range.\n";
    }
    cout << fixed << setprecision(4);
    cout << "Kernel-only time: " << kernelMs << " ms (" << kernelThroughputMHS << " MH/s)\n";
    cout << "End-to-end time:  " << e2eMs << " ms (" << e2eThroughputMHS << " MH/s)\n";
    cout << "==========================================\n";
}

// ==========================================
// 6. MAIN
// ==========================================
int main(int argc, char* argv[]) {
    if (argc < 4) {
        cout << "Usage:\n"
             << "  ./mining_cuda mine <difficulty> <block_size>\n"
             << "  ./mining_cuda fixed <difficulty> <block_size> <exponent>\n"
             << "Difficulties: 16, 18, 20, 22 | Block sizes: 64, 128, 256, 512 | Exponents: 18, 20, 22, 24\n";
        return 1;
    }

    string mode = argv[1];
    unsigned int difficulty = static_cast<unsigned int>(stoul(argv[2]));
    unsigned int blockSize = static_cast<unsigned int>(stoul(argv[3]));

    if (mode == "mine") {
        runCUDA(mode, difficulty, blockSize, 0);
    } else if (mode == "fixed" && argc == 5) {
        unsigned int exponent = static_cast<unsigned int>(stoul(argv[4]));
        runCUDA(mode, difficulty, blockSize, exponent);
    } else {
        cerr << "Error: Invalid arguments.\n";
        return 1;
    }
    return 0;
}
