# Pause 2.0 implementation

The checked-in iOS 17+ app opens into the care routines and accessible guides experience. Focus sessions, the coach, and Screen Time abstractions also exist. Auth, Keychain, Supabase migrations and social code are present but account routing is not currently active. The adaptive project extends the local app without changing sign-in requirements or the existing SwiftData session schema.

| Surface | Implementation |
| --- | --- |
| Intelligence | Pure Swift bounded features, five policies, eligible feedback, explanations, local model state |
| Planning | Dependency-aware scheduling, independent validation, replanning, schedule comparison |
| Product | Study entry on Today, context and alternatives, post-session feedback, focus lab, privacy controls |
| Research | Independent Python simulator and benchmark, consent-gated event model, participant-level analysis |
| Verification | Swift unit and UI coverage, shared numerical fixture, synthetic runs, CI |

Risks to track: missing feedback biases self-reported outcomes, overrides cannot be credited to a suggested arm, changing model schemas must not modify old sessions, and demo data must stay outside personal state. Screen Time enforcement remains entitlement-dependent. Existing account and social services are not a source of behavioral history. Any participant recruitment requires separate approval and consent.

## Persistence boundaries

- Existing `IntentionalSession` SwiftData rows remain compatible. The recoverable Codable timer draft gained optional fields only, including pause timestamps and the recommendation payload.
- A separate JSON file under Application Support stores learning observations, tasks and optional research events. The directory is excluded from system backup on write. iOS complete file protection and atomic replacement are requested for writes.
- The version 1 journal is capped at 120 observations and has configurable retention. The bandit reconstructs its regularized state from this journal. Corrupted or unknown-version data remains on disk until the user explicitly deletes it. The timer and baseline recommendation still open.
- The research event stream is bounded to 300 events per enrollment. Export uses a typed allowlist. Withdrawal clears app-held consent and events. Any previously shared file has a separate lifecycle.
- Synthetic histories are value types constructed in the lab. A demo scheduler uses a separate working copy. Neither writes to personal storage.
