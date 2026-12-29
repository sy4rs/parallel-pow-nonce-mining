
import os
import pandas as pd
import matplotlib.pyplot as plt

# =========================================================
# CONFIGURATION
# =========================================================

RESULTS_DIR = "results"
GRAPHS_DIR = os.path.join(RESULTS_DIR, "graphs")

DIFFICULTIES = [16, 18, 20, 22]
THREAD_COUNTS = [1, 2, 4, 8, 12]
SCHEDULES = ["static", "dynamic"]
WORKLOADS = [18, 20, 22, 24]

os.makedirs(GRAPHS_DIR, exist_ok=True)

# =========================================================
# LOAD BENCHMARK DATA
# =========================================================

seq_mining = pd.read_csv(
    os.path.join(RESULTS_DIR, "sequential_mining_benchmark.csv")
)

seq_fixed = pd.read_csv(
    os.path.join(RESULTS_DIR, "sequential_fixed_workload_benchmark.csv")
)

omp_mining = pd.read_csv(
    os.path.join(RESULTS_DIR, "openmp_mining_benchmark.csv")
)

omp_fixed = pd.read_csv(
    os.path.join(RESULTS_DIR, "openmp_fixed_workload_benchmark.csv")
)

# Validate required columns
required = {
    "seq_mining": (seq_mining, ["difficulty", "time_seconds", "throughput_hps"]),
    "seq_fixed": (seq_fixed, ["workload", "time_seconds", "throughput_hps"]),
    "omp_mining": (omp_mining, ["difficulty", "threads", "schedule", "time_seconds", "throughput_hps"]),
    "omp_fixed": (omp_fixed, ["workload", "threads", "schedule", "time_seconds", "throughput_hps"]),
}

for name, (df, columns) in required.items():
    missing = set(columns) - set(df.columns)
    if missing:
        raise ValueError(f"{name} is missing columns: {sorted(missing)}")

# =========================================================
# HELPER FUNCTIONS
# =========================================================

def save_graph(filename):
    plt.tight_layout()
    path = os.path.join(GRAPHS_DIR, filename)
    plt.savefig(path, dpi=300, bbox_inches="tight")
    plt.close()
    print(f"Saved: {path}")


def configure_graph(title, xlabel, ylabel):
    plt.title(title, fontsize=13, fontweight="bold")
    plt.xlabel(xlabel)
    plt.ylabel(ylabel)
    plt.grid(True, linestyle="--", alpha=0.4)
    plt.legend()


# =========================================================
# GRAPH 1: SEQUENTIAL EXECUTION TIME
# =========================================================

summary = (
    seq_mining.groupby("difficulty")["time_seconds"]
    .agg(["mean", "std"])
    .reset_index()
)

plt.figure(figsize=(9, 5))

plt.errorbar(
    summary["difficulty"],
    summary["mean"],
    yerr=summary["std"].fillna(0),
    marker="o",
    capsize=5,
    linewidth=2,
    label="Sequential CPU"
)

plt.xticks(DIFFICULTIES)

configure_graph(
    "Sequential CPU - Execution Time",
    "Difficulty (Leading Zero Bits)",
    "Mean Execution Time (seconds)"
)

save_graph("sequential_execution_time.png")


# =========================================================
# GRAPH 2: SEQUENTIAL THROUGHPUT
# =========================================================

summary = (
    seq_mining.groupby("difficulty")["throughput_hps"]
    .agg(["mean", "std"])
    .reset_index()
)

plt.figure(figsize=(9, 5))

plt.errorbar(
    summary["difficulty"],
    summary["mean"] / 1e6,
    yerr=summary["std"].fillna(0) / 1e6,
    marker="o",
    capsize=5,
    linewidth=2,
    label="Sequential CPU"
)

plt.xticks(DIFFICULTIES)

configure_graph(
    "Sequential CPU - Hashing Throughput",
    "Difficulty (Leading Zero Bits)",
    "Mean Throughput (MH/s)"
)

save_graph("sequential_throughput.png")


# =========================================================
# GRAPH 3: OPENMP THREAD SCALING
# =========================================================

for difficulty in DIFFICULTIES:

    data = omp_mining[
        omp_mining["difficulty"] == difficulty
    ]

    summary = (
        data.groupby(["threads", "schedule"])["time_seconds"]
        .mean()
        .reset_index()
    )

    plt.figure(figsize=(9, 5))

    for schedule in SCHEDULES:

        selected = summary[
            summary["schedule"] == schedule
        ].sort_values("threads")

        plt.plot(
            selected["threads"],
            selected["time_seconds"],
            marker="o",
            linewidth=2,
            label=schedule.capitalize()
        )

    plt.xticks(THREAD_COUNTS)

    configure_graph(
        f"OpenMP Thread Scaling - Difficulty {difficulty}",
        "Number of Threads",
        "Mean Execution Time (seconds)"
    )

    save_graph(
        f"openmp_thread_scaling_diff{difficulty}.png"
    )


# =========================================================
# GRAPH 4: OPENMP SPEEDUP
# BASELINE = SEQUENTIAL CPU
# =========================================================

for difficulty in DIFFICULTIES:

    sequential_time = seq_mining[
        seq_mining["difficulty"] == difficulty
    ]["time_seconds"].mean()

    data = omp_mining[
        omp_mining["difficulty"] == difficulty
    ]

    summary = (
        data.groupby(["threads", "schedule"])["time_seconds"]
        .mean()
        .reset_index()
    )

    plt.figure(figsize=(9, 5))

    for schedule in SCHEDULES:

        selected = summary[
            summary["schedule"] == schedule
        ].sort_values("threads")

        speedup = (
            sequential_time / selected["time_seconds"]
        )

        plt.plot(
            selected["threads"],
            speedup,
            marker="o",
            linewidth=2,
            label=schedule.capitalize()
        )

    plt.xticks(THREAD_COUNTS)

    configure_graph(
        f"OpenMP Speedup - Difficulty {difficulty}",
        "Number of Threads",
        "Speedup (Sequential Time / OpenMP Time)"
    )

    save_graph(
        f"openmp_speedup_diff{difficulty}.png"
    )


# =========================================================
# GRAPH 5: OPENMP PARALLEL EFFICIENCY
# =========================================================

for difficulty in DIFFICULTIES:

    sequential_time = seq_mining[
        seq_mining["difficulty"] == difficulty
    ]["time_seconds"].mean()

    data = omp_mining[
        omp_mining["difficulty"] == difficulty
    ]

    summary = (
        data.groupby(["threads", "schedule"])["time_seconds"]
        .mean()
        .reset_index()
    )

    plt.figure(figsize=(9, 5))

    for schedule in SCHEDULES:

        selected = summary[
            summary["schedule"] == schedule
        ].sort_values("threads")

        speedup = (
            sequential_time / selected["time_seconds"]
        )

        efficiency = (
            speedup / selected["threads"]
        ) * 100

        plt.plot(
            selected["threads"],
            efficiency,
            marker="o",
            linewidth=2,
            label=schedule.capitalize()
        )

    plt.xticks(THREAD_COUNTS)

    configure_graph(
        f"OpenMP Parallel Efficiency - Difficulty {difficulty}",
        "Number of Threads",
        "Parallel Efficiency (%)"
    )

    save_graph(
        f"openmp_efficiency_diff{difficulty}.png"
    )


# =========================================================
# GRAPH 6: STATIC VS DYNAMIC SCHEDULING
# =========================================================

summary = (
    omp_mining[
        omp_mining["threads"] == max(THREAD_COUNTS)
    ]
    .groupby(["difficulty", "schedule"])["time_seconds"]
    .mean()
    .reset_index()
)

plt.figure(figsize=(9, 5))

for schedule in SCHEDULES:

    selected = summary[
        summary["schedule"] == schedule
    ]

    plt.plot(
        selected["difficulty"],
        selected["time_seconds"],
        marker="o",
        linewidth=2,
        label=schedule.capitalize()
    )

plt.xticks(DIFFICULTIES)

configure_graph(
    "OpenMP Static vs Dynamic Scheduling (12 Threads)",
    "Difficulty (Leading Zero Bits)",
    "Mean Execution Time (seconds)"
)

save_graph("openmp_static_vs_dynamic.png")



# =========================================================
# GRAPH 7: FIXED WORKLOAD THROUGHPUT COMPARISON
# =========================================================

seq_summary = (
    seq_fixed.groupby("workload")["throughput_hps"]
    .mean()
)

omp_summary = (
    omp_fixed[
        omp_fixed["threads"] == max(THREAD_COUNTS)
    ]
    .groupby(["workload", "schedule"])["throughput_hps"]
    .mean()
    .reset_index()
)

plt.figure(figsize=(9, 5))

labels = [f"FW-{w}" for w in WORKLOADS]

# Sequential throughput
plt.plot(
    labels,
    [seq_summary.loc[w] / 1e6 for w in WORKLOADS],
    marker="o",
    linewidth=2,
    label="Sequential CPU"
)

# OpenMP throughput
for schedule in SCHEDULES:

    selected = omp_summary[
        omp_summary["schedule"] == schedule
    ].set_index("workload")

    plt.plot(
        labels,
        [selected.loc[w, "throughput_hps"] / 1e6 for w in WORKLOADS],
        marker="o",
        linewidth=2,
        label=f"OpenMP 12 Threads ({schedule})"
    )

configure_graph(
    "Fixed Workload - Throughput Comparison",
    "Fixed Workload",
    "Mean Throughput (MH/s)"
)

save_graph("fixed_workload_comparison.png")



# =========================================================
# GRAPH 8: OPENMP FIXED WORKLOAD SCALING
# =========================================================

for workload in WORKLOADS:

    data = omp_fixed[
        omp_fixed["workload"] == workload
    ]

    summary = (
        data.groupby(["threads", "schedule"])["throughput_hps"]
        .mean()
        .reset_index()
    )

    plt.figure(figsize=(9, 5))

    for schedule in SCHEDULES:

        selected = summary[
            summary["schedule"] == schedule
        ].sort_values("threads")

        plt.plot(
            selected["threads"],
            selected["throughput_hps"] / 1e6,
            marker="o",
            linewidth=2,
            label=schedule.capitalize()
        )

    plt.xticks(THREAD_COUNTS)

    configure_graph(
        f"OpenMP Fixed Workload Scaling - FW-{workload}",
        "Number of Threads",
        "Mean Throughput (MH/s)"
    )

    save_graph(
        f"openmp_fixed_workload_FW{workload}.png"
    )


# =========================================================
# FINISHED
# =========================================================

print("\n==========================================")
print("ALL GRAPHS GENERATED SUCCESSFULLY!")
print(f"Graph location: {GRAPHS_DIR}")
print("==========================================")
