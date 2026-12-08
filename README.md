# Pause

Pause investigates whether private, explainable recommendations can help students choose focus sessions that fit their goals, time and energy. The iOS app includes an adaptive timer, a study scheduler, optional reflection, a Focus Laboratory and privacy controls. Its existing routine and accessible guide flows remain available from Today.

## Try the app

Open `Pause.xcodeproj` in Xcode, select the **Pause** scheme and an iOS simulator, then run. Pause opens on Today. Select **Plan a focus session** to begin, or set an optional nickname under **You → Settings**. The local workflow works without an account, API key or network connection.

Open **Focus history** or **Smart Planner** directly from Today. When the personal lists are empty, they open with 30 clearly labeled example focus sessions and five example assignments. **Insights** also previews example routine activity until you have activity of your own. Example sessions and assignments stay separate from personal records. Use **Show my sessions** or **Show my assignments** to check your data.

- Start with an intention, select a duration and inspect **Why this recommendation?**
- End a session and answer any feedback questions you choose.
- Open **Focus Laboratory** and advance the clearly labeled simulation to see the cold-start transition.
- Open **Smart Planner**, then compare schedules with the example workload or your own assignments.

iPhone simulator captures: [recommendation explanation](docs/screenshots/recommendation-explanation.png) and [validated study plan](docs/screenshots/validated-study-plan.png).

The deployment target is iOS 17. Use Xcode 26 for the checked-in app and optional on-device Coach features. Run `xcodegen generate` when changing `project.yml`. Screen Time shielding requires the separately configured entitlement described in [Screen Time setup](docs/SCREEN_TIME_SETUP.md).

## How it works

```mermaid
flowchart LR
    Context["Voluntary context"] --> Policies["Eligible durations and local policies"]
    History["Bounded local history"] --> Policies
    Policies --> Choice["Recommendation, evidence and override"]
    Choice --> Timer["Timer and optional reflection"]
    Timer --> History
    Timer --> Consent["Separate approved-study consent"]
    Consent --> Export["User-initiated research JSON"]
    Tasks["Tasks, prerequisites and time windows"] --> Planner["Three scheduling strategies"]
    Planner --> Validator["Independent constraint validator"]
```

LinUCB uses bounded contextual features, ridge regularization and Cholesky solves. Feedback from overrides stays out of the recommended arm. The scheduler compares earliest deadline, weighted priority and bounded beam search. It reports work that could not fit and checks schedules independently.

## Reproduce the experiments

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r research/requirements.txt
swift test --package-path Packages/PauseCore
python -m unittest discover -s research
python -m research.benchmark --output /tmp/pause-results
python -m research.pilot_analysis --synthetic
swiftc -O -parse-as-library Packages/PauseCore/Sources/PauseCore/StudyScheduler.swift research/SchedulerBenchmark.swift -o /tmp/pause-scheduler
/tmp/pause-scheduler
swiftc -O -parse-as-library Packages/PauseCore/Sources/PauseCore/AdaptiveFocus.swift research/FocusPerformance.swift -o /tmp/pause-latency
/tmp/pause-latency
```

The checked-in benchmark uses seven synthetic profiles, 30 seeds, two feedback-missingness settings and five policies. Across paired 120-decision runs, mean reward was 0.552 for Fixed 25, 0.559 for Rule based, 0.512 for epsilon greedy, 0.544 for UCB, and 0.566 for LinUCB. LinUCB minus Fixed 25 was 0.0138 (seed-level approximate 95% interval 0.0107–0.0168). The tested policies produced zero ineligible actions. Across 48 synthetic scheduling instances, all 144 schedules passed validation.

![Measured synthetic reward curves, regret and seed-level intervals](research/results/policy_benchmark.png)

The simulator’s reward and oracle are specified by construction. Different environments, objectives and missingness patterns may change the ranking. There are no human-participant results. The build distributed from this repository keeps research enrollment disabled. See [Pilot protocol](docs/PILOT_PROTOCOL.md) for the planned study.

## Verify and inspect

```sh
xcodebuild -scheme Pause -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PauseTests -only-testing:PauseUITests/AdaptiveFocusUITests test
```

- [Implementation and data boundaries](docs/ADAPTIVE_IMPLEMENTATION.md)
- [Algorithm design and model card](docs/ALGORITHM_DESIGN.md)
- [Reproducibility, data dictionary and limitations](docs/REPRODUCIBILITY.md)
- [Threat model](docs/THREAT_MODEL.md)
- [Research report](docs/RESEARCH_REPORT.md)
- [Contributions and student exercises](CONTRIBUTIONS.md)
- [Machine-readable synthetic results](research/results)

Pause supports voluntary focus and reflection. The underlying LinUCB method is attributed in the [algorithm notes](docs/ALGORITHM_DESIGN.md). No license was supplied with the repository. Confirm licensing with the repository owner before redistribution.
