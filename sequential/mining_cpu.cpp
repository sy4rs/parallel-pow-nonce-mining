
#include <iostream>
#include <iomanip>
#include <sstream>
#include <string>
#include <cstdint>
#include <chrono>
#include <openssl/sha.h>

using namespace std;

// ==========================================
// 1. MINING CONFIGURATION
// ==========================================

const string HEADER = "PDC2026-PARALLEL-MINING";
const uint64_t MAX_NONCE = 4294967295ULL;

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

bool meetsDifficulty(const string& digest, unsigned int difficulty) {
    unsigned char hash[SHA256_DIGEST_LENGTH];

    // Convert hexadecimal digest back into bytes
    for (int i = 0; i < SHA256_DIGEST_LENGTH; i++) {
        string byteString = digest.substr(i * 2, 2);
        hash[i] = static_cast<unsigned char>(
            stoul(byteString, nullptr, 16)
        );
    }

    // Check complete zero bytes
    unsigned int fullBytes = difficulty / 8;

    for (unsigned int i = 0; i < fullBytes; i++) {
        if (hash[i] != 0) {
            return false;
        }
    }

    // Check remaining zero bits
    unsigned int remainingBits = difficulty % 8;

    if (remainingBits > 0) {
        unsigned char mask =
            static_cast<unsigned char>(0xFF << (8 - remainingBits));

        if ((hash[fullBytes] & mask) != 0) {
            return false;
        }
    }

    return true;
}

// ==========================================
// 5. PERFORMANCE REPORT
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
// 6. SEQUENTIAL MINING MODE
// ==========================================

void runMining(unsigned int difficulty) {
    uint64_t attempts = 0;
    bool found = false;

    uint32_t validNonce = 0;
    string validDigest;

    auto startTime = chrono::steady_clock::now();

    // Search nonce values in ascending order
    for (uint64_t nonce = 0; nonce <= MAX_NONCE; nonce++) {

        string nonceString = formatNonce(
            static_cast<uint32_t>(nonce)
        );

        string input = HEADER + nonceString;

        string digest = calculateSHA256(input);

        attempts++;

        if (meetsDifficulty(digest, difficulty)) {
            validNonce = static_cast<uint32_t>(nonce);
            validDigest = digest;
            found = true;

            // Stop because this is the smallest valid nonce
            break;
        }
    }

    auto endTime = chrono::steady_clock::now();

    double elapsedSeconds =
        chrono::duration<double>(endTime - startTime).count();

    cout << "\n========== SEQUENTIAL MINING ==========\n";

    cout << "Difficulty: "
         << difficulty << " leading zero bits\n";

    if (found) {
        cout << "Valid nonce (decimal): "
             << validNonce << "\n";

        cout << "Valid nonce (hex): "
             << formatNonce(validNonce) << "\n";

        cout << "SHA-256 digest: "
             << validDigest << "\n";
    } else {
        cout << "No valid nonce found in the nonce range.\n";
    }

    printPerformance(attempts, elapsedSeconds);

    cout << "======================================\n";
}

// ==========================================
// 7. FIXED-WORKLOAD BENCHMARK MODE
// ==========================================

void runFixedWorkload(
    unsigned int difficulty,
    unsigned int exponent
) {
    uint64_t workloadSize = 1ULL << exponent;

    uint64_t attempts = 0;

    bool found = false;

    uint32_t validNonce = 0;
    string validDigest;

    auto startTime = chrono::steady_clock::now();

    // Hash every nonce in the fixed workload
    for (uint64_t nonce = 0; nonce < workloadSize; nonce++) {

        string nonceString = formatNonce(
            static_cast<uint32_t>(nonce)
        );

        string input = HEADER + nonceString;

        string digest = calculateSHA256(input);

        attempts++;

        // Record the first valid nonce,
        // but continue hashing the entire workload.
        if (!found && meetsDifficulty(digest, difficulty)) {
            validNonce = static_cast<uint32_t>(nonce);
            validDigest = digest;
            found = true;
        }
    }

    auto endTime = chrono::steady_clock::now();

    double elapsedSeconds =
        chrono::duration<double>(endTime - startTime).count();

    cout << "\n========== FIXED-WORKLOAD BENCHMARK ==========\n";

    cout << "Difficulty: "
         << difficulty << " leading zero bits\n";

    cout << "Workload: FW-" << exponent << "\n";

    cout << "Total hashes required: "
         << workloadSize << "\n";

    if (found) {
        cout << "Smallest valid nonce (decimal): "
             << validNonce << "\n";

        cout << "Smallest valid nonce (hex): "
             << formatNonce(validNonce) << "\n";

        cout << "SHA-256 digest: "
             << validDigest << "\n";
    } else {
        cout << "No valid nonce found in this workload.\n";
    }

    printPerformance(attempts, elapsedSeconds);

    cout << "==============================================\n";
}

// ==========================================
// 8. MAIN FUNCTION
// ==========================================

int main(int argc, char* argv[]) {

    if (argc < 3) {
        cout << "Usage:\n";

        cout << "  Mining mode:\n";
        cout << "  ./mining_cpu mine <difficulty>\n\n";

        cout << "  Fixed-workload mode:\n";
        cout << "  ./mining_cpu fixed <difficulty> <exponent>\n\n";

        cout << "Supported difficulties: 16, 18, 20, 22\n";
        cout << "Supported workloads: 18, 20, 22, 24\n";

        return 1;
    }

    try {
        string mode = argv[1];

        unsigned int difficulty =
            static_cast<unsigned int>(stoul(argv[2]));

        // Validate difficulty
        if (difficulty != 16 &&
            difficulty != 18 &&
            difficulty != 20 &&
            difficulty != 22) {

            cerr << "Error: Invalid difficulty.\n";
            return 1;
        }

        if (mode == "mine") {

            if (argc != 3) {
                cerr << "Error: Mining mode requires only difficulty.\n";
                return 1;
            }

            runMining(difficulty);

        } else if (mode == "fixed") {

            if (argc != 4) {
                cerr << "Error: Fixed mode requires a workload exponent.\n";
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

            runFixedWorkload(difficulty, exponent);

        } else {
            cerr << "Error: Unknown operating mode.\n";
            return 1;
        }

    } catch (const exception& e) {
        cerr << "Error: Invalid command-line argument.\n";
        return 1;
    }

    return 0;
}
