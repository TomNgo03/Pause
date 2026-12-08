# Pause

**Pause gives your attention back. It suggests, explains why, and never decides for you or sends your data away.**

Most phone apps compete for attention. Pause started from a personal problem: with asthma, forgetting an inhaler matters, but plain reminders were easy to dismiss and a phone full of notifications made remembering harder. So Pause asks instead of nagging, explains every suggestion, and leaves the decision with you.

<p>
  <img src="docs/screenshots/today-mission.png" width="230" alt="Today: the mission and the three pillars">
  <img src="docs/screenshots/why-this-block.png" width="230" alt="Why this block? chart of expected fit and uncertainty for each length">
  <img src="docs/screenshots/promises.png" width="230" alt="Pause's promises with a live count of zero web requests">
</p>

## One mission, three pillars

| Pillar | What you can do | What makes it different |
| --- | --- | --- |
| **Prepare** | Gentle check-ins for routines (like an inhaler check) and step-by-step guides that fade as you learn | Every reminder offers *now*, *a better moment* or *not needed today*. "Later" is a plan, not a failure. |
| **Focus** | A focus block sized for your time, energy and task, plus a Smart Planner for assignments | An on-device learning model (LinUCB) explains itself: a chart of how well each length should fit, the top reasons in plain words, and what would change the suggestion. |
| **Reflect** | "What helped this week" and focus history | Counts of what came up, never a score. "Patterns Pause noticed. You decide what they mean." |

## Ethics you can check in the app

Open **Today → See our promises** during a demo:

- **Live privacy check.** Pause counts every web request it makes. The default build shows **0**, and a test fails if launch makes any request.
- **What Pause stores.** Every kind of stored data, where it lives and how long it is kept.
- **What Pause will never do.** No account, cloud, ads or tracking. No streaks or guilt. No diagnosis. Your choice always wins.
- **Honest explanations.** Every number on "Why this block?" is computed by the same model that made the suggestion, and the "what would change this" line comes from re-running that model, not from generated text.
- **Honest evidence.** The benchmark below uses **synthetic** student profiles. There are no human-participant results yet, and research enrollment is off in this build.

## Try it

Open `Pause.xcodeproj` in Xcode 26, choose the **Pause** scheme and an iPhone simulator, and run. No account, API key or network connection is needed. The 4-minute live demo path is in [docs/DEMO_SCRIPT.md](docs/DEMO_SCRIPT.md).

Focus history and Smart Planner open with clearly labeled example data until you have your own. The focus coach uses a simple starter rule until you have 10 sessions with a reflection; after that it learns from you. To see a learned explanation straight away, turn on **Preview with example sessions** on the focus screen. It uses labelled example data and saves nothing. A one-page summary for judges is in [docs/PITCH.md](docs/PITCH.md).

The deployment target is iOS 17. Run `xcodegen generate` after changing `project.yml`. Screen Time shielding needs a separate entitlement ([Screen Time setup](docs/SCREEN_TIME_SETUP.md)). Accounts and social features are parked behind the `PAUSE_SOCIAL` build flag and are not in the default app.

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
