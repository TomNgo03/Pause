"""Run paired simulations. Every record describes a synthetic environment."""
import argparse
import csv
import json
import math
import platform
import statistics
import sys
from pathlib import Path
from time import perf_counter_ns

import numpy as np

from research.bandits import ACTIONS, POLICIES, Policy, eligible, features, feedback_reward

ABLATIONS = {
    "full": ([], {}),
    "no_time": ([4, 5, 6, 7], {}),
    "no_history": ([11, 12], {}),
    "no_task": ([3, 8, 9, 10], {}),
    "no_energy": ([2], {}),
    "no_discount": ([], {"discount": 1.0}),
    "low_exploration": ([], {"alpha": 0.2}),
    "high_exploration": ([], {"alpha": 1.2}),
    "equal_reward_weights": ([], {"weights": (0.25,) * 4}),
}


def environment(profile, seed, periods, missing, max_delay):
    rng = np.random.default_rng(seed)
    for index in range(periods):
        hour = int(rng.integers(7, 23))
        energy, difficulty = map(int, rng.integers(1, 4, size=2))
        minutes = int(rng.choice([15, 20, 28, 38, 50, 65]))
        category = int(rng.integers(0, 4))
        target = {
            "short": 15, "long": 40, "morning": 35 if hour < 12 else 15,
            "afternoon": 15 if hour < 12 else 35, "variable": max(10, minutes - 9),
            "sparse": 20, "changing": 35 if index < periods // 2 else 10,
        }[profile] + 4 * (energy - 2) - 3 * (difficulty - 2) + (category - 1)
        shift = float(rng.normal(0, 0.25))
        probability = {arm: 1 / (1 + math.exp(-(1.8 - abs(arm - target) / 7 + shift))) for arm in ACTIONS}
        suppressed = rng.random() < max(missing, 0.65 if profile == "sparse" else 0)
        delay = int(rng.integers(0, max_delay + 1))
        yield (minutes, energy, difficulty, hour, 1 + index % 7, category), probability, suppressed, delay, rng.random(5)


def run(profile, seed, periods, rate, config, name, ablation=None):
    mask, variants = ABLATIONS[ablation] if ablation else ([], {})
    policy = Policy(name, variants.get("alpha", config["alpha"]), variants.get("discount", config["discount"]))
    pending, rewards, regret, timings, curve = [], [], [], [], []
    violations = 0
    for index, (context, probability, missing, delay, draws) in enumerate(
            environment(profile, seed, periods, rate, config["max_delay"])):
        for _, arm, x, reward, intention in sorted((row for row in pending if row[0] <= index), key=lambda row: row[0]):
            policy.update(arm, x, reward, intention)
        pending = [row for row in pending if row[0] > index]
        x = features(*context, [entry[2] for entry in policy.history])
        x[mask] = 0
        candidates = eligible(*context[:2])
        started = perf_counter_ns()
        action = policy.choose(candidates, x, context[1], context[2], draws[4])
        timings.append((perf_counter_ns() - started) / 1000)
        if action not in candidates:
            violations += 1
            action = candidates[0]
        p = probability[action]
        feedback = [float(draw < p) for draw in draws[:4]]
        r = feedback_reward(feedback, variants.get("weights", (0.45, 0.25, 0.15, 0.15)))
        rewards.append(feedback_reward(feedback))
        regret.append(max(probability[a] for a in candidates) - p)
        curve.append(p)
        if not missing:
            pending.append((index + delay + 1, action, x, r, float(draws[0] < p)))
    sizes = [matrix.nbytes for matrix in policy.matrices.values()] + [response.nbytes for response in policy.responses.values()]
    state_bytes = sum(sizes) + sum(entry[1].nbytes for entry in policy.history)
    return rewards, regret, timings, curve, violations, state_bytes


def interval(values):
    mean = statistics.mean(values)
    spread = 1.96 * statistics.stdev(values) / math.sqrt(len(values)) if len(values) > 1 else 0
    return {"mean": mean, "lower_95": mean - spread, "upper_95": mean + spread}


def columns(rows, file):
    with file.open("w", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=Path("research/config.json"))
    parser.add_argument("--output", type=Path, default=Path("research/results"))
    parser.add_argument("--smoke", action="store_true")
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    seeds = range(config["seed_start"], config["seed_start"] + (2 if args.smoke else config["seeds"]))
    horizons = [20] if args.smoke else config["horizons"]
    profiles = config["profiles"][:2] if args.smoke else config["profiles"]
    rows, ablations, series = [], [], {}
    args.output.mkdir(parents=True, exist_ok=True)
    for profile in profiles:
        for rate in config["missing_feedback"]:
            for seed in seeds:
                for name in POLICIES:
                    rewards, regret, timings, curve, violations, size = run(profile, seed, max(horizons), rate, config, name)
                    series.setdefault(name, []).append((np.cumsum(rewards), np.cumsum(regret)))
                    for horizon in horizons:
                        rows.append(dict(source="synthetic", profile=profile, missing_rate=rate, seed=seed, policy=name,
                                         horizon=horizon, total_reward=sum(rewards[:horizon]),
                                         average_reward=statistics.mean(rewards[:horizon]),
                                         pseudo_regret=sum(regret[:horizon]), final_20_expected=statistics.mean(curve[max(0,horizon-20):horizon]),
                                         post_change_early_expected=statistics.mean(curve[horizon//2:horizon//2+min(15,horizon//2)]),
                                         median_us=statistics.median(timings[:horizon]), p95_us=float(np.quantile(timings[:horizon], 0.95)),
                                         upper_state_array_bytes=size, violations=violations))
                if profile in {"morning", "changing"} and rate == config["missing_feedback"][0]:
                    for ablation in ABLATIONS:
                        rewards, regret, *_ = run(profile, seed, max(horizons), rate, config, "linear", ablation)
                        ablations.append(dict(source="synthetic", profile=profile, seed=seed, variant=ablation,
                                              mean_reward=statistics.mean(rewards), pseudo_regret=sum(regret)))
    rows_final = [row for row in rows if row["horizon"] == max(horizons)]
    summary = {}
    for name in POLICIES:
        matching = [r for r in rows_final if r["policy"] == name]
        # Use the independent seed as the interval unit, averaging environments and rates within seed.
        by_seed = [statistics.mean(r["average_reward"] for r in matching if r["seed"] == seed) for seed in seeds]
        summary[name] = dict(average_reward=interval(by_seed),
                             pseudo_regret=statistics.mean(r["pseudo_regret"] for r in matching),
                             median_us=statistics.median(r["median_us"] for r in matching),
                             p95_us_across_runs=statistics.median(r["p95_us"] for r in matching),
                             max_state_array_bytes=max(r["upper_state_array_bytes"] for r in matching),
                             violations=sum(r["violations"] for r in matching))
    references = {(row["profile"], row["seed"], row["missing_rate"]): row["average_reward"]
                  for row in rows_final if row["policy"] == "fixed"}
    for name in POLICIES:
        paired = [statistics.mean(r["average_reward"] - references[r["profile"], r["seed"], r["missing_rate"]]
                                  for r in rows_final if r["policy"] == name and r["seed"] == seed) for seed in seeds]
        summary[name]["paired_delta_vs_fixed"] = interval(paired)
    columns(rows, args.output / "bandit_runs.csv")
    if ablations:
        columns(ablations, args.output / "ablation_runs.csv")
    metadata = dict(source="synthetic only", smoke=args.smoke, python=sys.version.split()[0], numpy=np.__version__,
                    machine=platform.platform(), seed_values=list(seeds), config=config, policies=summary)
    (args.output / "summary.json").write_text(json.dumps(metadata, indent=2) + "\n")
    plot(series, summary, args.output)
    plot_sensitivity(rows_final, ablations, args.output)
    print(json.dumps(summary, indent=2))
    if any(row["violations"] for row in rows):
        raise SystemExit("A policy returned an ineligible action")


def plot(series, summary, output):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, axes = plt.subplots(1, 3, figsize=(13, 4), layout="constrained")
    for name, runs in series.items():
        for axis, title, values in zip(axes, ("Cumulative reward", "Cumulative pseudo-regret"), zip(*runs)):
            axis.plot(np.mean(values, axis=0), label=name)
            axis.set(title=title, xlabel="Decision")
    axes[0].legend()
    means = [metric["average_reward"]["mean"] for metric in summary.values()]
    radii = [metric["average_reward"]["upper_95"] - metric["average_reward"]["mean"] for metric in summary.values()]
    axes[2].errorbar(means, list(summary), xerr=radii, fmt="o", capsize=4)
    axes[2].set(title="Reward per decision · 95% interval", xlabel="Mean across synthetic settings")
    fig.suptitle("Pause policy benchmark • synthetic behavior only", fontweight="bold")
    fig.savefig(output / "policy_benchmark.png", dpi=155)
    plt.close(fig)


def plot_sensitivity(rows, ablations, output):
    import matplotlib.pyplot as plt

    fig, axes = plt.subplots(1, 2, figsize=(11, 4.5), layout="constrained")
    rates = sorted({row["missing_rate"] for row in rows})
    for policy in POLICIES:
        means = [statistics.mean(row["average_reward"] for row in rows if row["policy"] == policy and row["missing_rate"] == rate)
                 for rate in rates]
        axes[0].plot(rates, means, marker="o", label=policy)
    axes[0].set(title="Feedback missingness", xlabel="Configured missingness", ylabel="Mean reward")
    axes[0].legend()
    if ablations:
        grouped = {name: statistics.mean(row["mean_reward"] for row in ablations if row["variant"] == name)
                   for name in ABLATIONS}
        axes[1].axvline(0, color="gray", linewidth=1)
        axes[1].barh(list(grouped), [value - grouped["full"] for value in grouped.values()])
        axes[1].set(title="LinUCB sensitivity on two profiles", xlabel="Mean difference from full model")
    else:
        axes[1].set_axis_off()
    fig.suptitle("Pause sensitivity analysis • synthetic behavior only", fontweight="bold")
    fig.savefig(output / "policy_sensitivity.png", dpi=155)
    plt.close(fig)


if __name__ == "__main__":
    main()
