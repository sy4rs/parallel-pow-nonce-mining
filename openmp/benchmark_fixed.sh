#!/bin/bash

OUTPUT="results/openmp_fixed_workload_benchmark.csv"

mkdir -p results

echo "difficulty,workload,threads,schedule,run,attempts,time_seconds,throughput_hps" > "$OUTPUT"

for exponent in 18 20 22 24
do
    for schedule in static dynamic
    do
        for threads in 1 2 4 8 12
        do
            for run in 1 2 3 4 5
            do
                echo "FW-$exponent | Threads=$threads | Schedule=$schedule | Run=$run"

                RESULT=$(./openmp/mining_openmp fixed 18 "$exponent" "$threads" "$schedule")

                ATTEMPTS=$(echo "$RESULT" | awk '/Attempted hashes:/ {print $3}')
                TIME=$(echo "$RESULT" | awk '/Execution time:/ {print $3}')
                THROUGHPUT=$(echo "$RESULT" | awk '/Hashing throughput:/ {print $3}')

                if [ -z "$ATTEMPTS" ] || [ -z "$TIME" ] || [ -z "$THROUGHPUT" ]; then
                    echo "ERROR: Benchmark failed. Stopping."
                    exit 1
                fi

                echo "18,$exponent,$threads,$schedule,$run,$ATTEMPTS,$TIME,$THROUGHPUT" >> "$OUTPUT"
            done
        done
    done
done

echo ""
echo "Fixed-workload benchmarks completed!"
echo "Results saved to $OUTPUT"
