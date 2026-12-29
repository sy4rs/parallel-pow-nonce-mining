
#include <iostream>
#include <iomanip>
#include <sstream>
#include <string>
#include <cstdint>
#include <chrono>
#include <algorithm>
#include <limits>
#include <omp.h>
#include <openssl/sha.h>

using namespace std;

// ==========================================
// 1. MINING CONFIGURATION
// ==========================================

const string HEADER = "PDC2026-PARALLEL-MINING";
const uint64_t MAX_NONCE = 4294967295ULL;
const uint64_t CHUNK_SIZE = 100000ULL;

// ==========================================
// 2. NONCE FORMATTER
// ==========================================

string formatNonce(uint32_t nonce) {
    stringstream ss;

    ss << hex << nouppercase
       << setfill('0')
       << setw(8)
       << nonce;

    return ss.str();
}

// ==========================================
// 3. SHA-256 HASH FUNCTION
// ==========================================

string calculateSHA256(const string& input) {
    unsigned char hash[SHA256_DIGEST_LENGTH];

    SHA256(
        reinterpret_cast<const unsigned char*>(input.data()),
        input.size(),
        hash
    );

    stringstream ss;

    for (int i = 0; i < SHA256_DIGEST_LENGTH; i++) {
        ss << hex << nouppercase
           << setfill('0')
           << setw(2)
           << static_cast<unsigned int>(hash[i]);
    }

    return ss.str();
}

// ==========================================
// 4. DIFFICULTY CHECKER
// ==========================================

bool meetsDifficulty(
    const string& digest,
    unsigned int difficulty
) {
    unsigned char hash[SHA256_DIGEST_LENGTH];

    for (int i = 0; i < SHA256_DIGEST_LENGTH; i++) {
        hash[i] = static_cast<unsigned char>(
            stoul(digest.substr(i * 2, 2), nullptr, 16)
        );
    }

    unsigned int fullBytes = difficulty / 8;

    for (unsigned int i = 0; i < fullBytes; i++) {
        if (hash[i] != 0) {
            return false;
        }
    }

    unsigned int remainingBits = difficulty % 8;

    if (remainingBits > 0) {
        unsigned char mask =
            static_cast<unsigned char>(
                0xFF << (8 - remainingBits)
            );

        if ((hash[fullBytes] & mask) != 0) {
            return false;
        }
    }

    return true;
}

// ==========================================
// 5. OPENMP CONFIGURATION
// ==========================================

void configureOpenMP(
    int threads,
    const string& scheduleType
) {
    omp_set_dynamic(0);
    omp_set_num_threads(threads);

    if (scheduleType == "static") {
        omp_set_schedule(omp_sched_static, 0);
    } else {
        omp_set_schedule(omp_sched_dynamic, 1000);
    }
}

// ==========================================
// 6. PERFORMANCE REPORT
// ==========================================

void printPerformance(
    uint64_t attempts,
    double elapsedSeconds
) {
    double throughput = 0.0;

    if (elapsedSeconds > 0) {
        throughput = attempts / elapsedSeconds;
    }

    cout << fixed << setprecision(6);

    cout << "\nExecution time: "
         << elapsedSeconds << " seconds\n";

    cout << "Attempted hashes: "
         << attempts << "\n";

    cout << setprecision(2);

    cout << "Hashing throughput: "
         << throughput << " H/s\n";
}

// ==========================================
// 7. OPENMP MINING MODE
// ==========================================

void runMining(unsigned int difficulty) {

    uint64_t attempts = 0;

    uint64_t smallestNonce =
        numeric_limits<uint64_t>::max();

    auto startTime = chrono::steady_clock::now();

    // Process nonce candidates in ascending chunks.
    // Each chunk is fully checked before moving forward.

    for (uint64_t chunkStart = 0;
         chunkStart <= MAX_NONCE;
         chunkStart += CHUNK_SIZE) {

        uint64_t chunkEnd = min(
            chunkStart + CHUNK_SIZE,
            MAX_NONCE + 1
        );

        uint64_t chunkSmallest =
            numeric_limits<uint64_t>::max();

        #pragma omp parallel for schedule(runtime) \
            reduction(min:chunkSmallest) \
            reduction(+:attempts)

        for (long long nonce =
                 static_cast<long long>(chunkStart);
             nonce < static_cast<long long>(chunkEnd);
             nonce++) {

            string nonceString =
                formatNonce(static_cast<uint32_t>(nonce));

            string input = HEADER + nonceString;

            string digest = calculateSHA256(input);

            attempts++;

            if (meetsDifficulty(digest, difficulty)) {

                chunkSmallest = min(
                    chunkSmallest,
                    static_cast<uint64_t>(nonce)
                );
            }
        }

        // All smaller chunks have already been checked.
        // Therefore, this is the smallest valid nonce.

        if (chunkSmallest != numeric_limits<uint64_t>::max()) {
            smallestNonce = chunkSmallest;
            break;
        }
    }

    auto endTime = chrono::steady_clock::now();

    double elapsedSeconds =
        chrono::duration<double>(
            endTime - startTime
        ).count();

    cout << "\n========== OPENMP MINING ==========\n";

    cout << "Difficulty: "
         << difficulty
         << " leading zero bits\n";

    if (smallestNonce != numeric_limits<uint64_t>::max()) {

        uint32_t nonce =
            static_cast<uint32_t>(smallestNonce);

        cout << "Valid nonce (decimal): "
             << nonce << "\n";

        cout << "Valid nonce (hex): "
             << formatNonce(nonce) << "\n";

        cout << "SHA-256 digest: "
             << calculateSHA256(
                    HEADER + formatNonce(nonce)
                ) << "\n";

    } else {
        cout << "No valid nonce found in the nonce range.\n";
    }

    cout << "Threads: "
         << omp_get_max_threads() << "\n";

    printPerformance(attempts, elapsedSeconds);

    cout << "===================================\n";
}

// ==========================================
// 8. FIXED-WORKLOAD BENCHMARK MODE
// ==========================================

void runFixedWorkload(
    unsigned int difficulty,
    unsigned int exponent
) {

    uint64_t workloadSize = 1ULL << exponent;

    uint64_t attempts = 0;

    uint64_t smallestNonce =
        numeric_limits<uint64_t>::max();

    auto startTime = chrono::steady_clock::now();

    // Every nonce must be hashed exactly once.
    // No early stopping is allowed in fixed mode.

    #pragma omp parallel for schedule(runtime) \
        reduction(min:smallestNonce) \
        reduction(+:attempts)

    for (long long nonce = 0;
         nonce < static_cast<long long>(workloadSize);
         nonce++) {

        string nonceString =
            formatNonce(static_cast<uint32_t>(nonce));

        string input = HEADER + nonceString;

        string digest = calculateSHA256(input);

        attempts++;

        if (meetsDifficulty(digest, difficulty)) {

            smallestNonce = min(
                smallestNonce,
                static_cast<uint64_t>(nonce)
            );
        }
    }

    auto endTime = chrono::steady_clock::now();

    double elapsedSeconds =
        chrono::duration<double>(
            endTime - startTime
        ).count();

    cout << "\n========== OPENMP FIXED WORKLOAD ==========\n";

    cout << "Difficulty: "
         << difficulty
         << " leading zero bits\n";

    cout << "Workload: FW-"
         << exponent << "\n";

    cout << "Total hashes required: "
         << workloadSize << "\n";

    if (smallestNonce != numeric_limits<uint64_t>::max()) {

        uint32_t nonce =
            static_cast<uint32_t>(smallestNonce);

        cout << "Smallest valid nonce (decimal): "
             << nonce << "\n";

        cout << "Smallest valid nonce (hex): "
             << formatNonce(nonce) << "\n";

        cout << "SHA-256 digest: "
             << calculateSHA256(
                    HEADER + formatNonce(nonce)
                ) << "\n";

    } else {
        cout << "No valid nonce found in this workload.\n";
    }

    cout << "Threads: "
         << omp_get_max_threads() << "\n";

    printPerformance(attempts, elapsedSeconds);

    cout << "============================================\n";
}

// ==========================================
// 9. MAIN FUNCTION
// ==========================================

int main(int argc, char* argv[]) {

    if (argc < 5) {

        cout << "Usage:\n\n";

        cout << "Mining mode:\n";
        cout << "./mining_openmp mine <difficulty> <threads> <static|dynamic>\n\n";

        cout << "Fixed-workload mode:\n";
        cout << "./mining_openmp fixed <difficulty> <exponent> <threads> <static|dynamic>\n\n";

        cout << "Supported difficulties: 16, 18, 20, 22\n";
        cout << "Supported workloads: 18, 20, 22, 24\n";

        return 1;
    }

    try {

        string mode = argv[1];

        unsigned int difficulty =
            static_cast<unsigned int>(stoul(argv[2]));

        if (difficulty != 16 &&
            difficulty != 18 &&
            difficulty != 20 &&
            difficulty != 22) {

            cerr << "Error: Invalid difficulty.\n";
            return 1;
        }

        int threads;
        string scheduleType;

        if (mode == "mine") {

            if (argc != 5) {
                cerr << "Error: Invalid mining arguments.\n";
                return 1;
            }

            threads = stoi(argv[3]);
            scheduleType = argv[4];

        } else if (mode == "fixed") {

            if (argc != 6) {
                cerr << "Error: Invalid fixed-workload arguments.\n";
                return 1;
            }

            unsigned int exponent =
                static_cast<unsigned int>(stoul(argv[3]));

            if (exponent != 18 &&
                exponent != 20 &&
                exponent != 22 &&
                exponent != 24) {

                cerr << "Error: Invalid workload exponent.\n";
                return 1;
            }

            threads = stoi(argv[4]);
            scheduleType = argv[5];

        } else {

            cerr << "Error: Unknown operating mode.\n";
            return 1;
        }

        if (threads < 1) {
            cerr << "Error: Thread count must be at least 1.\n";
            return 1;
        }

        if (scheduleType != "static" &&
            scheduleType != "dynamic") {

            cerr << "Error: Schedule must be static or dynamic.\n";
            return 1;
        }

        configureOpenMP(threads, scheduleType);

        if (mode == "mine") {
            runMining(difficulty);
        } else {
            runFixedWorkload(
                difficulty,
                static_cast<unsigned int>(stoul(argv[3]))
            );
        }

    } catch (const exception& e) {

        cerr << "Error: Invalid command-line argument.\n";
        return 1;
    }

    return 0;
}
