# Parallel Proof-of-Work Nonce Mining

A Parallel and Distributed Computing project implementing Proof-of-Work nonce discovery using three approaches:

1. Sequential CPU (C++)
2. Parallel CPU using OpenMP
3. GPU acceleration using NVIDIA CUDA

## Project Overview

The objective is to find the smallest nonce that produces a SHA-256 hash satisfying a specified difficulty level.

All implementations use the same hashing rules and input format to ensure correctness and fair performance comparisons.

## Mining Configuration

| Parameter | Configuration |
|---|---|
| Header | `PDC2026-PARALLEL-MINING` |
| Hash algorithm | SHA-256 |
| Nonce range | 0 – 4,294,967,295 |
| Nonce format | 8 lowercase hexadecimal characters |
| Difficulty levels | 16, 18, 20, 22 leading zero bits |

## Project Structure

```text
parallel-pow-nonce-mining/
├── sequential/
│   └── mining_cpu.cpp
├── openmp/
│   └── mining_openmp.cpp
├── cuda/
│   └── mining_cuda.cu
├── results/
│   ├── benchmark.csv
│   └── graphs/
├── report/
│   └── report.pdf
├── docs/
│   └── AI_reference.md
├── .gitignore
└── README.md
```

## Technologies

- C++
- OpenSSL
- OpenMP
- NVIDIA CUDA
- Git and GitHub
- Ubuntu on Windows Subsystem for Linux (WSL)

## Implementations

### 1. Sequential CPU

The baseline implementation uses a single CPU thread to search nonce values in ascending order.

Features:
- SHA-256 hashing using OpenSSL.
- Smallest valid nonce discovery.
- Configurable mining difficulty.
- Execution time and hashing throughput measurement.
- Fixed-workload benchmarking.

### 2. OpenMP CPU

*Implementation in progress.*

The OpenMP implementation will parallelize nonce discovery across multiple CPU threads.

Planned experiments:
- Different thread counts.
- Static and dynamic scheduling.
- Speedup and parallel efficiency.
- Fixed-workload benchmarking.

### 3. NVIDIA CUDA GPU

*Implementation in progress.*

The CUDA implementation will perform SHA-256 hashing inside GPU kernels.

Planned experiments:
- Different CUDA block sizes.
- GPU kernel execution time.
- End-to-end execution time.
- Fixed-workload benchmarking.

## Compilation and Execution

### Sequential CPU

Requirements:
- GCC/G++
- OpenSSL development library

Compile:

```bash
g++ -O2 -std=c++17 sequential/mining_cpu.cpp -o sequential/mining_cpu -lcrypto
```

Run mining mode:

```bash
./sequential/mining_cpu mine 16
```

Run fixed-workload mode:

```bash
./sequential/mining_cpu fixed 18 18
```

Supported difficulties: `16`, `18`, `20`, `22`.

Supported fixed workloads: `18`, `20`, `22`, `24`.

## Performance Evaluation

The project evaluates:

- Execution time.
- Hashing throughput (H/s).
- Parallel speedup.
- OpenMP parallel efficiency.
- CUDA kernel-only and end-to-end performance.
- Fixed-workload throughput.

Timed experiments will be repeated at least five times, with mean and standard deviation reported.

## Contributors

- Amsyar — Sequential CPU and OpenMP implementation.
- Ammar — CUDA implementation.

## Course

Parallel and Distributed Computing

## Project Status

Sequential CPU implementation completed and undergoing benchmark verification. OpenMP and CUDA implementations are in progress.
