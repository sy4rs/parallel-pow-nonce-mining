
#!/bin/bash

OUTPUT="results/openmp_mining_benchmark.csv"

mkdir -p results

echo "difficulty,threads,schedule,run,attempts,time_seconds,throughput_hps" > "$OUTPUT"

for difficulty in 16 18 20 22
do
    for schedule in static dynamic
    do
        for threads in 1 2 4 8 12
        do
            for run in 1 2 3 4 5
            do
                echo "Difficulty=$difficulty Threads=$threads Schedule=$schedule Run=$run"

                RESULT=$(./openmp/mining_openmp mine "$difficulty" "$threads" "$schedule")

                ATTEMPTS=$(echo "$RESULT" | awk '/Attempted hashes:/ {print $3}')
                TIME=$(echo "$RESULT" | awk '/Execution time:/ {print $3}')
                THROUGHPUT=$(echo "$RESULT" | awk '/Hashing throughput:/ {print $3}')

                echo "$difficulty,$threads,$schedule,$run,$ATTEMPTS,$TIME,$THROUGHPUT" >> "$OUTPUT"
            done
        done
    done
done

echo "All difficulty benchmarks completed!"
