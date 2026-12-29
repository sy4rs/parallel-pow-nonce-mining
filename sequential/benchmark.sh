#!/bin/bash

OUTPUT="results/sequential_mining_benchmark.csv"

mkdir -p results

echo "difficulty,run,attempts,time_seconds,throughput_hps" > "$OUTPUT"

for difficulty in 16 18 20 22
do
    for run in 1 2 3 4 5
    do
        echo "Difficulty=$difficulty | Run=$run"

        RESULT=$(./sequential/mining_cpu mine "$difficulty")

        ATTEMPTS=$(echo "$RESULT" | awk '/Attempted hashes:/ {print $3}')
        TIME=$(echo "$RESULT" | awk '/Execution time:/ {print $3}')
        THROUGHPUT=$(echo "$RESULT" | awk '/Hashing throughput:/ {print $3}')

        if [ -z "$ATTEMPTS" ] || [ -z "$TIME" ] || [ -z "$THROUGHPUT" ]; then
            echo "ERROR: Benchmark failed at difficulty $difficulty, run $run."
            exit 1
        fi

        echo "$difficulty,$run,$ATTEMPTS,$TIME,$THROUGHPUT" >> "$OUTPUT"
    done
done

echo ""
echo "Sequential benchmarks completed!"
echo "Results saved to $OUTPUT"
