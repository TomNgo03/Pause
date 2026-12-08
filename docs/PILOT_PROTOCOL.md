# Exploratory Pilot Protocol

## Question

Is Pause understandable, acceptable, technically reliable, and promising enough for longer evaluation?

## Participants and duration

- 8–12 voluntary high-school participants
- 5–7 days of use after a brief in-person introduction
- Guardian and school approval where required

## Measures

- Sessions planned
- Reflections completed
- Self-reported intention completion: yes, partly, no, skipped
- Perceived control: in control, neutral, distracted, skipped
- Extension frequency
- Technical failures
- Would-use-again response
- Short exit interview themes

## Exclusions

Do not collect grades, diagnoses, message content, search history, exact URLs, or public rankings. Do not claim causal or medical effects.

## Reporting template

Report participant retention, total sessions, medians or percentages, repeated feedback themes, technical limitations, and design changes. Clearly label results as self-reported and exploratory.

## Comparative phase

After the feasibility pilot, request separate approval for a two-to-four-week exploratory study. Target 30–60 volunteers if approved and feasible. Document recruitment, sample-size justification, consent, guardian permission as applicable, and participant withdrawal procedures before data collection.

One design is a parallel comparison with assignment to fixed duration, rule-based and adaptive conditions. Freeze the primary outcome before reviewing exports: each participant’s proportion of eligible answered sessions with a fully completed intention. Secondary analyses can consider perceived control, feedback participation, acceptance, burden and reliability. Report missingness and withdrawals separately. `research.pilot_analysis` analyzes participant-level proportions and bootstrap contrasts. The synthetic option demonstrates the pipeline.

Enrollment is disabled in the default app. Only an authorized pilot build may enable `PauseApprovedStudyEnrollment` in Info.plist after the approved consent text and study contact information are provisioned. Obtain consent outside the app where required. The app can delete local events during withdrawal. Clarify procedures for any data a study team already received.

