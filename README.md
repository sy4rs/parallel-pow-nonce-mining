## Compilation and Execution

### Requirements

- Ubuntu Linux or WSL2
- GCC/G++ with C++17 support
- OpenSSL development library
- OpenMP support
- NVIDIA CUDA Toolkit and a compatible NVIDIA GPU (for CUDA implementation)

Install the CPU dependencies on Ubuntu:

```bash
sudo apt update
sudo apt install build-essential libssl-dev
```

### 1. Sequential CPU

Compile:

```bash
g++ -O2 -std=c++17 sequential/mining_cpu.cpp -o sequential/mining_cpu -lcrypto
```

**Mining mode**

Find the smallest valid nonce for the specified difficulty:

```bash
./sequential/mining_cpu mine 16
./sequential/mining_cpu mine 18
./sequential/mining_cpu mine 20
./sequential/mining_cpu mine 22
```

**Fixed-workload mode**

Evaluate a predetermined number of nonce candidates:

```bash
./sequential/mining_cpu fixed 18 18
./sequential/mining_cpu fixed 20 20
./sequential/mining_cpu fixed 22 22
./sequential/mining_cpu fixed 24 24
```

### 2. OpenMP CPU

Compile:

```bash
g++ -O2 -std=c++17 -fopenmp openmp/mining_openmp.cpp -o openmp/mining_openmp -lcrypto
```

**Mining mode**

General command format:

```bash
./openmp/mining_openmp mine <difficulty> <threads> <schedule>
```

Examples:

```bash
./openmp/mining_openmp mine 16 4 static
./openmp/mining_openmp mine 18 8 dynamic
./openmp/mining_openmp mine 20 12 static
./openmp/mining_openmp mine 22 12 dynamic
```

**Fixed-workload mode**

General command format:

```bash
./openmp/mining_openmp fixed <workload> <threads> <schedule>
```

Examples:

```bash
./openmp/mining_openmp fixed 18 4 static
./openmp/mining_openmp fixed 20 8 dynamic
./openmp/mining_openmp fixed 22 12 static
./openmp/mining_openmp fixed 24 12 dynamic
```

Available thread configurations used in the experiments:

- 1, 2, 4, 8 and 12 threads.
- Static and dynamic scheduling.

### 3. NVIDIA CUDA GPU

Compile:

```bash
nvcc -O3 -arch=sm_75 cuda/mining_cuda.cu -o cuda/mining_cuda -lcrypto
```

The `sm_75` architecture flag targets the NVIDIA Tesla T4 used in the experiments.

**Mining mode**

General command format:

```bash
./cuda/mining_cuda mine <difficulty> <block_size>
```

**Fixed-workload mode**

General command format:

```bash
./cuda/mining_cuda fixed <workload> <block_size>
```

CUDA block sizes evaluated:

- 64 threads per block.
- 128 threads per block.
- 256 threads per block.
- 512 threads per block.

Use the same difficulty and workload configurations as the CPU implementations when comparing results.

**Note:** CUDA execution requires a compatible NVIDIA GPU and an installed CUDA Toolkit.

### Benchmark Modes

The project supports two benchmark modes:

| Mode | Description |
|---|---|
| Mining | Searches for the smallest nonce satisfying the specified SHA-256 difficulty and stops after finding a valid result. |
| Fixed workload | Evaluates a predetermined number of nonce candidates without early termination, allowing hashing throughput comparisons. |

Fixed workload configurations:

| Workload | Number of candidates |
|---|---:|
| FW-18 | 262,144 |
| FW-20 | 1,048,576 |
| FW-22 | 4,194,304 |
| FW-24 | 16,777,216 |

### Performance Evaluation

The experiments evaluate:

- Execution time.
- Hashing throughput (H/s or MH/s).
- Parallel speedup.
- OpenMP parallel efficiency.
- CUDA kernel-only execution time.
- CUDA end-to-end execution time.
- Fixed-workload hashing throughput.

Each experiment is repeated five times, with the mean and standard deviation reported.