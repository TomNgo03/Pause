# Pause roadmap

**Goal:** a focus coach that learns how you work, explains every suggestion, and never sends your data off the phone.

Read `CLAUDE.md` first. Do one task at a time, in the order of the "Suggested order" section unless the owner says otherwise. Each task lists why it matters, what to change, and how to know it's done. Sizes: **S** is under a day, **M** is 1–3 days, **L** is about a week.

Labels:
- **Owner decision**: ask the owner the stated question before starting.
- **Student-led**: the owner writes the core logic; Claude reviews, tests and wires it in.

## Competition sprint (December 2026)

This sprint comes before the suggested order for now. Pause is being shown in a live CS-competition demo, so the sprint unified the app under one mission with three pillars (Prepare, Focus, Reflect). It also added model-computed "why" explanations with counterfactuals, a promises screen with a live web-request count, and a "What helped this week" card. The demo path is in `docs/DEMO_SCRIPT.md`, and the choices are in `DECISIONS.md`. P0.4 and P0.6 resume after the competition.

## Suggested order

| Step | Tasks | Why this order |
| --- | --- | --- |
| 1 | P0.1, P0.3, P0.4, P0.6 | Smaller scope, a testable core, safe storage and CI before anything new |
| 2 | P1.1, P1.2, P1.3 | Better learning: richer signals, sharing across durations, warm start |
| 3 | P2.1, P2.2, P2.3 | Connect the planner to the learned model and the real calendar |
| 4 | P1.4, P1.5, P1.6 | Stochastic policy, off-policy evaluation, honest explanations and calibration |
| 5 | P3.1–P3.6 | Native Apple features that also produce more feedback |
| 6 | P4.x, P5.x, P6.x | Privacy guarantees, real evidence, polish |

If time is short, these five matter most: **P2.1, P1.2, P1.1 + P1.5, P3.1/P3.2, P5.1**.

---

## Phase 0: Foundation

### P0.1 Park features outside the core (S) · Owner decision
**Question for the owner:** "Hide the social hub, accounts, Supabase and achievements by default? The code stays, behind a build flag."
**Why:** they add little to the core idea, increase scope, and put data about minors in the cloud.
**Do:**
- Add a compilation condition `PAUSE_SOCIAL`, off by default, set through `project.yml`.
- Behind it, hide the social and account entry points (tab bar, profile, onboarding).
- Don't construct `AuthService` or `SocialStore` in `AppModel` unless the flag is on.
**Done when:**
- The default build makes no network request at launch, verified with a `URLProtocol` stub test.
- The social UI is unreachable in the default build.
- Existing tests pass.
- `docs/THREAT_MODEL.md` is updated.

### P0.2 Merge the AI Coach into the Smart Planner (M) · Owner decision
**Question for the owner:** "Remove the separate Coach screen and make 'Break a goal into tasks' a step inside Smart Planner?"
**Do:**
- In Smart Planner, let the user type a goal and a deadline.
- Generate subtasks with `AIPlanningService` (on-device model, or the offline fallback) and show them for review.
- Turn accepted subtasks into `StudyTask`s with estimates and prerequisites, then schedule them.
- Remove the `.aiPlanner` route.
**Done when:**
- Goal → reviewed tasks → validated schedule works offline.
- A unit test covers converting an `AIPlan` into `StudyTask`s, including the prerequisite order.

### P0.3 Extract a `PauseCore` Swift package (M)
**Why:** the algorithms become testable on Linux and macOS in seconds, and the line between UI and logic becomes visible.
**Do:**
- Create `Packages/PauseCore` (platforms iOS 17 / macOS 14, Foundation only).
- Move `AdaptiveFocus`, the feature engine, `FocusFeedback`, `ReflectionTheme`, `StudyScheduler` and their types into it, and make the needed API `public`.
- Add it to `project.yml` under `packages:` and import it in the app.
- Move the matching unit tests to `Packages/PauseCore/Tests`.
**Done when:**
- `swift test` passes on macOS and on Ubuntu.
- The app and the remaining app tests build and pass.
- A new CI job runs `swift test` on `ubuntu-latest`.

### P0.4 Versioned, protected storage (M)
**Why:** focus data is split between a JSON file and UserDefaults, without encryption-at-rest guarantees or migration tests.
**Do:**
- Move `CareStore` state out of UserDefaults into a versioned file next to `study-v1.json`. Keep simple preferences in UserDefaults.
- Write every store file atomically with `.completeFileProtection`.
- Add a `migrate(from:)` path with fixture files for every past version.
- Hold reflection free text in a separate file encrypted with a CryptoKit key stored in the Keychain.
**Done when:**
- Migration tests load the old JSON and UserDefaults fixtures without data loss.
- Deleting all local data removes every file and the Keychain key, checked by a test.
- The data dictionary is updated.

### P0.5 Split the large views and adopt Swift 6 (M)
**Do:**
- Split `AdaptiveFocusView.swift` into `FocusPlanView`, `FocusExplanationView`, `FocusLaboratoryView` and `FocusPrivacyView`.
- Turn on Swift 6 language mode, or `SWIFT_STRICT_CONCURRENCY=complete`, and fix the warnings.
**Done when:** the app builds with no concurrency warnings, and UI tests still pass. Don't change behavior in this task.

### P0.6 Stronger CI (S)
**Do:**
- Add a code-coverage summary to the macOS job.
- Add a SwiftLint config with a small rule set that matches the existing style.
- Upload the benchmark smoke-test `summary.json` as an artifact.
**Done when:** CI fails on lint errors and failing tests, and coverage shows in the job summary.

---

## Phase 1: Learning

### P1.1 Record implicit signals (S)
**Why:** answering a survey is optional, and up to 40% of feedback is missing in the benchmark. The session already knows things the model ignores.
**Do:**
- Add optional fields to `FocusObservation`: `completionRatio` (actual / planned), `extensionMinutes`, `pauseSeconds`, `endedEarly`, and later `shieldAttempts`.
- Fill them from `SessionDraft` (`actualEnd`, `extensionMinutes`, `accumulatedPauseSeconds`).
- Don't use them in the reward yet.
**Done when:** old files decode (migration test), new sessions store the signals, and the data dictionary lists them.

### P1.2 Share learning across durations: hybrid LinUCB (L)
**Why:** each block length currently learns alone, so a good 20-minute session teaches nothing about 25 minutes. Sharing should shorten cold start.
**Do:**
- Implement hybrid LinUCB (Li et al., 2010). Shared features combine context and duration: normalized duration, duration², duration × energy, duration × the hour cycle. Each duration keeps its own per-arm term.
- Keep disjoint LinUCB as a selectable policy.
- Mirror it in `bandits.py` and extend `policy_fixture.json`.
- Add `hybrid` to the benchmark and record regret over the first 20 decisions as a new metric.
**Done when:**
- The cross-language fixture matches to 1e-9.
- The benchmark reports hybrid against disjoint, with intervals, for each profile.
- Hybrid becomes the default only if it's no worse overall and better on early regret. Otherwise, document why it wasn't adopted.
- Explanations still come from the actual model.

### P1.3 Warm-start prior (M) · Student-led
**Why:** learning from zero means 10 sessions on a starter rule. A population prior can start closer.
**Do:**
- Replace the zero prior mean with a prior θ₀ (and prior precision), fitted on held-out synthetic profiles now and on pilot data later.
- Ridge becomes `A = λI + Σ w x xᵀ` and `b = λθ₀ + Σ w r x`.
- Make the cold-start threshold a parameter, and pick it from the benchmark's early-regret curve.
**Done when:**
- Leave-one-profile-out results show early regret with and without the prior.
- The prior is a small checked-in JSON file with documented provenance.
- `ALGORITHM_DESIGN.md` explains it.

### P1.4 Thompson sampling with recorded propensities (M)
**Why:** off-policy evaluation (P1.5) needs the probability with which each choice was made, and LinUCB is deterministic.
**Do:**
- Add a Bayesian linear regression policy that samples from the posterior. Use a seeded generator so tests are reproducible.
- Estimate each decision's propensity with N = 200 posterior draws, and store it on `FocusDecision`, clamped to at least 0.01.
- Mirror it in Python.
**Done when:**
- Propensities sum to 1 across eligible durations (test).
- The benchmark includes Thompson sampling.
- Research export includes the propensity.

### P1.5 Off-policy evaluation (M)
**Why:** this lets you estimate how a new policy would have done using logged sessions, without running a new study. It's research-grade.
**Do:**
- Add `research/off_policy.py` with IPS, self-normalized IPS and doubly robust estimators.
- Validate them in the simulator, where each policy's true value is known.
- Report bias, variance and interval coverage across seeds.
**Done when:**
- A results table and plot are in `research/results/`, with a section in `RESEARCH_REPORT.md`.
- Tests check that the estimators are unbiased on a small known example.

### P1.6 Use implicit signals in the reward (M)
**Do:**
- When explicit feedback is missing, use a down-weighted proxy built from the P1.1 signals, such as completion ratio without extensions or long pauses. Define it in one place in Swift and Python.
- Compare at 10% and 40% missing feedback in the benchmark.
**Done when:**
- Benchmark results with and without the proxy are reported.
- The proxy is adopted only if it helps.
- The explanation sheet says when a proxy was used.

### P1.7 Counterfactual explanations and calibration (M)
**Do:**
- On the explanation sheet, show a chart of expected rating and uncertainty for every duration.
- Show the top inputs that pushed the estimate.
- Add one "what would change this" line, computed by re-running the policy with energy or time of day changed.
- In the Focus Laboratory, add a reliability diagram (predicted reward bins against observed) and a Brier score once there are at least 20 observations.
**Done when:**
- Every number shown comes from the model.
- The counterfactual is computed, never generated by AI.
- Charts have accessibility labels.
- Unit tests cover the counterfactual and the calibration bins.

### P1.8 Recommend break length (S, stretch)
Extend the action to block plus break (3/5/10 min) only if the benchmark shows a benefit. Otherwise record it in `DECISIONS.md` as tried and rejected.

---

## Phase 2: Planner

### P2.1 Connect the planner to the learned model (M)
**Why:** this is the most important integration. The planner and the bandit don't talk to each other today.
**Do:**
- When the planner chooses block lengths for a time window, ask the focus model which duration it expects to be best for that time of day and the task's difficulty. Use that as the preferred length.
- Learn an energy-by-hour profile from the user's own observations (smoothed, with a neutral default) and prefer high-energy hours for high-priority work.
- Show "sized from your history" on blocks that use the model.
**Done when:**
- With example history, blocks follow the learned lengths (test).
- With no history, behavior is unchanged (test).
- The validator still passes on all benchmark instances.

### P2.2 Read free time from the calendar (M)
**Do:**
- Request read-only calendar access with EventKit, as an optional step.
- Turn busy events into protected time, and the remaining time into planner windows.
- Handle denied permission and all-day events.
- Store nothing from the calendar; read it at planning time only.
**Done when:**
- A unit test with mocked events produces the correct windows.
- The permission-denied path works.
- The privacy docs are updated.

### P2.3 Automatic re-planning (M)
**Do:**
- When a planned block is missed, ended early or extended, update the task's remaining minutes.
- Re-solve from now, keeping completed blocks locked (`StudyScheduler.solve` already accepts `locked`).
- Show a one-line summary of what changed. Use only local notifications.
**Done when:**
- Tests cover missed, partial and extended cases.
- Locked blocks never move.
- The validator passes.

### P2.4 Measure the optimality gap (S)
Extend the existing exact reference to splittable tasks on a coarse grid, and report beam search's gap from optimal in the scheduler benchmark and the research report.

### P2.5 Spaced-repetition review for exams (M)
Add an "exam" task type. Generate review sessions with FSRS intervals before the exam date, and feed them to the planner as tasks. Test the interval generation against published FSRS reference values.

---

## Phase 3: Native Apple features

### P3.1 Live Activity and Dynamic Island (M)
**Do:**
- Add a widget extension target in `project.yml` with an ActivityKit Live Activity: time remaining, intention, and a pause/resume App Intent button.
- Start it when a session starts and end it on finish.
**Done when:** it works on a device and the simulator, ends correctly when the app is killed (stale date), and has UI-test coverage where possible.

### P3.2 Interactive widget (S)
A home/lock-screen widget showing the next suggested block, with a "Start" App Intent button. The widget reads only a small shared summary through an App Group, never the full history.

### P3.3 App Intents, Shortcuts and Focus filter (M)
**Do:**
- Add intents: "Start a focus block", "What should I focus on?", "Log a reflection".
- Add an App Shortcuts provider.
- Add a `SetFocusFilterIntent` so turning on iOS Study Focus can start Pause.
**Done when:** the intents run from Shortcuts and Siri, and the Focus filter appears in Settings → Focus.

### P3.4 Make the Screen Time extension real (L) · Owner decision
**Question for the owner:** "Do you have, or will you request, the Family Controls entitlement?"
**Do:**
- Add DeviceActivityMonitor and ShieldAction extension targets and an App Group.
- Shield the chosen apps during a session.
- Count attempts to open a shielded app as `shieldAttempts`, the P1.1 implicit signal. Store counts only, never which app.
**Done when:** it works on a device with the entitlement, and the app builds and runs without it (existing `PAUSE_SCREEN_TIME` flag).

### P3.5 Apple Watch app (L)
A watchOS target with a haptic countdown and a one-tap reflection ("Did you finish what you intended?" yes / partly / no), sent to the phone with WatchConnectivity. Logic comes from `PauseCore`. More answers mean faster learning.

### P3.6 On-device AI for reflection tagging (M)
**Do:**
- Use Foundation Models with a `@Generable` struct to tag reflection text with the existing `ReflectionTheme` cases, keeping the lexicon as the fallback.
- Build an evaluation set of at least 100 short student-style reflections, labeled by the owner.
- Report precision and recall for the lexicon against the model.
**Done when:**
- The evaluation script and results are checked in.
- The model is used only if it beats the lexicon.
- Text never leaves the device.

---

## Phase 4: Privacy guarantees

### P4.1 Local differential privacy for research exports (M)
Add randomized response for yes/no fields and bounded Laplace noise for durations. Document the ε per export. Tests check the noise distribution and the privacy budget accounting. Show the guarantee in plain words on the consent screen.

### P4.2 Privacy ledger (S)
Create one `DataInventory` source listing every stored field: purpose, retention, and whether it can be exported. Generate both a "What Pause stores" screen and the docs table from it. A test fails if an exported field is missing from the inventory.

### P4.3 Network guard test (S)
Add a UI or unit test with a `URLProtocol` that fails on any request during onboarding, a focus session, reflection and planning in the default build.

---

## Phase 5: Evidence

### P5.1 Pilot build (M) · Owner decision
**Question for the owner:** "Who approves the pilot (school or guardians), and when?"
**Do:**
- Add a `Pilot` configuration and scheme that enables `PauseApprovedStudyEnrollment` and randomizes the policy condition.
- Write a TestFlight checklist in `docs/PILOT_PROTOCOL.md`.
**Done when:** the default build still has enrollment disabled (test), and the pilot build exports data with propensities and DP noise.

### P5.2 Analyze the real data (M) · Student-led
Run `pilot_analysis` and the P1.5 off-policy evaluation on the exports, and write the results into `RESEARCH_REPORT.md`, keeping them separate from the synthetic results.

---

## Phase 6: Quality

### P6.1 Property-based tests for the scheduler (S)
Generate random task sets (seeded). Check that every produced schedule passes the validator and that unscheduled work is reported. Include a fuzz test for the validator with malformed input.

### P6.2 Accessibility audit (M)
Cover VoiceOver labels and order on every study screen, the largest Dynamic Type size (no clipping), Reduce Motion, and contrast in dark mode. Add UI tests at the largest text size for the main flow.

### P6.3 Vietnamese localization (M)
Move strings into a String Catalog and add Vietnamese. The owner reviews the translations. Add a UI test running in Vietnamese.

### P6.4 Performance budget (S)
Add a unit test that fails if `recommend` takes over 5 ms with 120 history records on CI hardware, and keep `research/FocusPerformance.swift` results up to date.

---

## DECISIONS.md template

```markdown
## <Task ID> <Title> — <date>
- Chose: <what was implemented>
- Alternatives: <what else was considered>
- Evidence: <benchmark or test numbers, before → after, labeled synthetic/real>
- Owner review: ______
```
