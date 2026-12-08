# Pause: notes for Claude

Read this before every task. The roadmap is in `PLAN.md`; work on one task from it at a time.

## What Pause is

An iOS app (SwiftUI, iOS 17+, built with Xcode 26) that helps students choose focus sessions. Its core is:

- **Adaptive focus.** `Packages/PauseCore/Sources/PauseCore/AdaptiveFocus.swift` holds a disjoint LinUCB contextual bandit. It recommends a block length (10/15/20/25/35/45 min) from 13 bounded features, solves with Cholesky, and discounts older feedback by 0.98. A starter rule is used until there are 10 learnable observations. Every decision stores its feature vector, per-feature contributions and uncertainty, so it can be explained.
- **Smart Planner.** `Packages/PauseCore/Sources/PauseCore/StudyScheduler.swift` schedules tasks with three strategies (earliest deadline, priority, beam search) and checks every plan with an independent validator.
- **Reflection.** Optional questions after a session become a 0–1 reward (weights 0.45/0.25/0.15/0.15, renormalized; at least 0.25 weight must be answered or nothing is learned). A small English keyword lexicon (`ReflectionTheme.classify`) tags free text.
- **Privacy.** Focus data stays on the device. Research enrollment is disabled in the distributed build (`PauseApprovedStudyEnrollment` in Info.plist).

The overall goal: **a focus coach that learns how you work, explains every suggestion, and never sends your data off the phone.** Judge every change against that sentence.

## Repository map

| Path | Contents |
| --- | --- |
| `Pause/App/` | `PauseApp`, `AppModel` (routes, shared stores), `RootView` (route switch, tab bar) |
| `Packages/PauseCore/` | Swift package (Foundation only, iOS 17 / macOS 14, builds on Linux): `AdaptiveFocus`, feature engine, `FocusFeedback`, `ReflectionTheme`, `StudyScheduler`, with their tests in `Tests/PauseCoreTests` |
| `Pause/Domain/` | App-side logic: `IntentionalSession` (SessionDraft, SwiftData model), `ExampleData`, care routines |
| `Pause/Features/` | SwiftUI screens. `AdaptiveFocusView.swift` holds the focus planner, explanation sheet, Focus Laboratory and privacy screen |
| `Pause/Infrastructure/` | Stores and services: `FocusStudyStore` (JSON at Application Support/PauseFocus/study-v1.json), `CareStore` and `PreferencesStore` (UserDefaults), `AIPlanningService` (on-device Foundation Models with an offline fallback), `ScreenTimeService`, Supabase `AuthService`/`SocialStore` (only built with `PAUSE_SOCIAL`) |
| `Pause/Design/PauseTheme.swift` | Colors and shared components: `EditorialCard`, `PrimaryButtonStyle`, `SoftButtonStyle`, `MetricPill`, `PauseIcon` |
| `PauseTests/`, `PauseUITests/` | XCTest app unit tests (stores, sessions, example data) and UI tests |
| `research/` | Python reference implementation (`bandits.py`), benchmark, pilot analysis, cross-language fixture (`policy_fixture.json`), results |
| `ScreenTimeExtensions/` | DeviceActivity monitor source. **Not yet a build target**; it is compiled only under `PAUSE_SCREEN_TIME`, which nothing sets |
| `supabase/` | Edge functions and migrations for the social and account features |
| `docs/` | Algorithm design, reproducibility, threat model, ethics, pilot protocol, research report |

## Commands

```sh
# Regenerate the Xcode project after adding/removing files or targets (project.yml is the source of truth)
xcodegen generate

# Core model and scheduler tests (macOS or Linux, seconds)
swift test --package-path Packages/PauseCore

# iOS unit + adaptive UI tests (CI runs the same)
xcodebuild -scheme Pause -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:PauseTests -only-testing:PauseUITests/AdaptiveFocusUITests test

# Python reference, benchmark and analysis
python3 -m venv .venv && source .venv/bin/activate
python -m pip install -r research/requirements.txt
python -m unittest discover -s research
python -m research.benchmark --smoke --output /tmp/pause-benchmark   # quick
python -m research.benchmark --output /tmp/pause-results            # full, before/after algorithm changes
python -m research.pilot_analysis --synthetic
```

Pause has no onboarding; the app opens on Today. Use `accessibilityIdentifier` on any control a test taps.

## Rules

**Project files**
- `Pause.xcodeproj` is generated. When you add, move or delete a file or target, edit `project.yml`, run `xcodegen generate`, and commit both.
- Don't touch the demo material: `Pause/Features/DemoStoryView.swift`, the `PauseDemo` scheme, `PauseUITests/PauseDemoUITests.swift`, `outputs/`, `tools/mux_pause_demo.swift`. It is out of scope.

**Algorithm changes**
- Any change to features, rewards, the solver or policies in Swift must be mirrored in `research/bandits.py`, with `research/policy_fixture.json` regenerated, so the cross-language test still passes.
- Run the full benchmark before and after. Put the before/after numbers in the pull request and in `docs/RESEARCH_REPORT.md`. Never edit result files by hand.
- Keep explanations truthful: any number shown to the user must come from the model that made the decision.
- Synthetic results must always be labeled as synthetic. Never write or imply human-participant results that don't exist.

**Privacy (non-negotiable)**
- Focus, reflection and planner data never leave the device. Add no network calls, analytics, crash reporters or third-party SDKs unless a task explicitly says so.
- New stored fields must be optional or have defaults, migrate old data, be covered by retention and deletion, and be listed in `docs/REPRODUCIBILITY.md` (data dictionary).
- Don't enable research enrollment in the default build.
- On-device AI only (`FoundationModels`, behind `#if canImport(FoundationModels)` and `@available(iOS 26, *)`), always with a non-AI fallback.

**Swift and UI style**
- Put pure model and scheduling logic in `Packages/PauseCore` (Foundation only, no SwiftUI or Apple-only frameworks, so it builds on Linux), with tests in `Packages/PauseCore/Tests`. App-only logic that needs SwiftData or care types stays in `Pause/Domain`.
- Study screens use `StudyPage`, `EditorialCard` and `PauseTheme`. They allow dark mode, so prefer the adaptive colors (`ink`, `muted`, `orange`, `paper`, `cream`) over fixed ones.
- Tap targets are at least 44 pt. Charts need an accessibility label. Respect Reduce Motion.
- Match the existing compact style. Don't reformat files you aren't otherwise changing.

**Workflow**
- Work directly on `main`: no task branches and no pull requests. When a task is done and its tests pass, commit it and push to `origin main`.
- Write or update tests first, then implement, then run every command above that applies.
- Tasks marked **Owner decision** need the owner's answer before you start. Tasks marked **Student-led** are for the owner to write; review and test them, but don't write the core logic.
- After each task, add a row to `DECISIONS.md` (what you chose, alternatives, why) and to the development log in `AI_USAGE.md`. Leave the "student decision/review" column for the owner.
- If a task turns out bigger or different than described, stop and explain before continuing.
