# Reproducibility and data dictionary

Use Python 3.13 with `research/requirements.txt`. Run commands from the repository root. `research/config.json` controls profiles, seeds, feedback delay and missingness, horizons, exploration and decay. Outcomes share random draws across policies. The 40-step metric is a prefix of each 120-step run. In the changing environment the shift occurs at decision 60. Timing and array-size measurements describe the Python implementation and this machine. Swift scheduling is benchmarked separately using the native optimizer.

| Artifact | Unit |
| --- | --- |
| bandit_runs.csv | Seed × profile × missingness × policy × horizon |
| ablation_runs.csv | Seed × profile × feature or hyperparameter variant |
| scheduler_runs.csv | Generated workload × strategy |
| summary.json | Configuration, machine, intervals and paired policy differences |
| pilot_synthetic.json | Participant-analysis pipeline check with invented input records |
| reflection_synthetic.json | Per-label binary confusion counts, precision, recall and F1 on authored examples |
| swift_latency.json | Optimized native Swift timing with a full 120-record journal |

Expected oracle reward is known from the synthetic response function. Pseudo-regret subtracts the chosen action’s expected reward from the best eligible action’s expected reward. Uncertainty intervals aggregate environments and missingness conditions within seed. Evaluation continues to use the canonical reward when training weights change in an ablation.

Research exports include schema version, random identifier, assigned policy, withdrawal flag and a list of relative days, minutes, completion and interaction flags, optional intention and control values, intervention count and technical-error flag. The person can omit reflections. Study exports have no raw text, account identifiers, location, exact date, or task title. The analysis rejects unknown fields and duplicate participant IDs, and computes bootstrap intervals from participant-level means. Report participant withdrawals from the study enrollment log as app withdrawal deletes local records.

The sample lab is a teaching tool. Its outcomes follow a deterministic constructed preference. It and the Python simulator provide no evidence of effects on students.

Compile `research/ReflectionBenchmark.swift` with `Packages/PauseCore/Sources/PauseCore/AdaptiveFocus.swift` using `swiftc -O -parse-as-library` and run the output from the repo root. The English examples were authored for the benchmark and do not constitute an independent human-rated validation set. The checked-in reflection metrics are descriptive. The native latency check uses 1,000 recommendations after 50 warm-up calls, with no simulator UI work included.
