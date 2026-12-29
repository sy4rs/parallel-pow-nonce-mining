
#!/bin/bash

OUTPUT="results/sequential_fixed_workload_benchmark.csv"

mkdir -p results

echo "difficulty,workload,run,attempts,time_seconds,throughput_hps" > "$OUTPUT"

for exponent in 18 20 22 24; do
    for run in 1 2 3 4 5; do

        echo "Workload=FW-$exponent | Run=$run"

        RESULT=$(./sequential/mining_cpu fixed 18 "$exponent")

        ATTEMPTS=$(echo "$RESULT" | awk '/Attempted hashes:/ {print $3}')
        TIME=$(echo "$RESULT" | awk '/Execution time:/ {print $3}')
        THROUGHPUT=$(echo "$RESULT" | awk '/Hashing throughput:/ {print $3}')

        if [ -z "$ATTEMPTS" ] || [ -z "$TIME" ] || [ -z "$THROUGHPUT" ]; then
            echo "ERROR: Benchmark failed at FW-$exponent, run $run."
            exit 1
        fi

        echo "18,$exponent,$run,$ATTEMPTS,$TIME,$THROUGHPUT" >> "$OUTPUT"

    done
done

echo "Sequential fixed-workload benchmarks completed!"
echo "Results saved to $OUTPUT"
