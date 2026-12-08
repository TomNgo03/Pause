# Threat model

Trust boundaries are the iOS app sandbox, user-initiated exports and the optional on-device Coach. The Supabase account, social hub and achievements are parked behind the `PAUSE_SOCIAL` compilation condition (P0.1): the default build does not compile `AuthService`, `SocialStore` or their screens, constructs no account or social service, and makes no network request at launch (`NetworkGuardTests`). The rows marked *PAUSE_SOCIAL builds only* apply only when that flag is set.

| Risk | Severity | Mitigation and validation |
| --- | --- | --- |
| Personal focus information exposed through research export | High | Typed allowlist, separate consent, manual export and schema tests. Relative patterns still carry re-identification risk. |
| Cross-user access in remote social tables (*PAUSE_SOCIAL builds only*) | High | RLS enabled on social tables. Migration 003 restricts membership insertion and room management. Apply and test with at least two accounts in staging before enabling remote social access. This run did not change remote state. |
| Unclear account deletion state (*PAUSE_SOCIAL builds only*) | High | Remote delete requires an authenticated session. SQL references cascade from the auth user. Local removal has separate controls. An authorized staging account is required to verify remote deletion end-to-end. |
| Session token exposure (*PAUSE_SOCIAL builds only*) | High | Existing Keychain storage. Service-role keys stay in Edge Function secrets. Coach requests and remote session refresh need a separate deployment review. |
| Malformed Coach output or instruction injection | Medium | Keep Coach validation and local fallback. The recommendation engine and scheduling validator accept typed data independently of generated text. |
| Corrupt or incompatible local model files | Medium | Decode a versioned bounded journal and start from baseline when unavailable. An explicit reset is available. |
| Lost or unlocked device, screenshots or prior exports | Medium | iOS sandbox and complete file protection for the adaptive journal. Existing SwiftData and timer storage use the app’s existing protections. Shared copies remain outside app control. |
| Supabase URL and publishable key still listed in `Info.plist` of the default build | Low |  Not secret and unused while `PAUSE_SOCIAL` is off, but they reveal the backend. Remove them from the default build when the privacy ledger (P4.2) lands. |
| Repeated or unwanted prompts | Medium | Opt-in in-app prompts, cooldown, daily cap and dismissal suppression. No inferred app-use events. |

Private histories do not feed social profiles or external Coach prompts. Scope excludes physical device forensics and disclosure by a recipient after export.
