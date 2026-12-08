# Decisions

One entry per roadmap task (see the template at the end of `PLAN.md`). The "Owner review" line is for the owner to fill in.

## P0.1 Park features outside the core — 2026-12-08
- Chose: a `PAUSE_SOCIAL` compilation condition, off by default, driven by the `PAUSE_SOCIAL_FLAG` build setting in `project.yml`. `AuthService`, `SocialStore`, `SocialModels`, `SpaceAchievement`, `AuthFlowView` and `SocialHubView` are wrapped in `#if PAUSE_SOCIAL`, and `AppModel` only declares `social`/`auth` under the flag. The Dashboard's "solar path" milestone strip uses the parked `PlanetJourney` type, so it is hidden under the same flag.
- Alternatives: excluding the files from the target in `project.yml` (hides the code from the default build entirely and lets it rot uncompiled in Xcode's navigator); a separate `Social` build configuration (heavier, doubles the scheme setup for a feature nobody ships now); deleting the code (owner chose to keep it).
- Evidence: the screens already had no route before this task, so nothing changes visually. `NetworkGuardTests` registers a recording `URLProtocol`, builds `AppModel` and runs launch reconciliation, and asserts zero requests; a second test asserts `AppModel` has no `social`/`auth` members. The app also builds with `PAUSE_SOCIAL_FLAG=PAUSE_SOCIAL`. Limits: the test covers `URLSession`-based requests made from `AppModel` construction and launch reconciliation, not requests made by the test host's own launch.
- Owner review: ______
