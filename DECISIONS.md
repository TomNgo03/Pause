# Decisions

One entry per roadmap task (see the template at the end of `PLAN.md`). The "Owner review" line is for the owner to fill in.

## P0.1 Park features outside the core — 2026-12-08
- Chose: a `PAUSE_SOCIAL` compilation condition, off by default, driven by the `PAUSE_SOCIAL_FLAG` build setting in `project.yml`. `AuthService`, `SocialStore`, `SocialModels`, `SpaceAchievement`, `AuthFlowView` and `SocialHubView` are wrapped in `#if PAUSE_SOCIAL`, and `AppModel` only declares `social`/`auth` under the flag. The Dashboard's "solar path" milestone strip uses the parked `PlanetJourney` type, so it is hidden under the same flag.
- Alternatives: excluding the files from the target in `project.yml` (hides the code from the default build entirely and lets it rot uncompiled in Xcode's navigator); a separate `Social` build configuration (heavier, doubles the scheme setup for a feature nobody ships now); deleting the code (owner chose to keep it).
- Evidence: the screens already had no route before this task, so nothing changes visually. `NetworkGuardTests` registers a recording `URLProtocol`, builds `AppModel` and runs launch reconciliation, and asserts zero requests; a second test asserts `AppModel` has no `social`/`auth` members. The app also builds with `PAUSE_SOCIAL_FLAG=PAUSE_SOCIAL`. Limits: the test covers `URLSession`-based requests made from `AppModel` construction and launch reconciliation, not requests made by the test host's own launch.
- Owner review: ______

## P0.3 Extract a PauseCore Swift package — 2026-12-08
- Chose: a local package at `Packages/PauseCore` (swift-tools 5.9, iOS 17 / macOS 14, Foundation only) holding `AdaptiveFocus.swift` (context, policies, feedback/reward, decision, observation, feature engine, LinUCB solver, `ReflectionTheme`) and `StudyScheduler.swift`, moved with `git mv` and with no logic changes. Every type the app uses is `public`, with explicit public initializers that keep the old memberwise labels and defaults. The app links it through `packages:` in `project.yml`. The model, scheduler and reflection-lexicon tests moved to `Packages/PauseCore/Tests`; the LinUCB fixture test still reads `research/policy_fixture.json` (by path), so Swift and Python share one fixture.
- Kept in the app: `ExampleData` (uses care-routine types), `InterventionPolicy` (lives in `FocusStudyStore`), `IntentionalSession`/`SessionDraft` (SwiftData), and the store, example-data and legacy-decoding tests.
- Alternatives: moving `ExampleData` and `InterventionPolicy` too (would drag care and store types into the core, or need splitting first); copying the fixture into the package as a resource (two copies that could drift); `@testable import` from the app instead of a public API (would hide the UI/logic boundary this task is meant to show).
- Evidence: `swift test` in the package: 6 tests pass on macOS. The three `research/*.swift` benchmarks still type-check against the moved files. Linux is covered by the new `core-linux` CI job (`swift:6.1` container); it was not run locally. No algorithm change, so no benchmark rerun.
- Owner review: ______
