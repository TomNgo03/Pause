# Pause Backend and Authentication Setup

> **Parked (P0.1).** The default build does not include accounts, the social hub or Supabase. Everything below applies only to a build with the `PAUSE_SOCIAL` compilation condition: set `PAUSE_SOCIAL_FLAG: PAUSE_SOCIAL` in `project.yml` (then `xcodegen generate`), or pass `PAUSE_SOCIAL_FLAG=PAUSE_SOCIAL` to `xcodebuild`. The account and social screens are kept in source but have no route yet.

In that build, Pause uses Supabase project `zbfvjtxfvdlnjleozlid`.

## Already implemented

- Email/password login
- Simple email/password signup for the one-month MVP
- Forgot-password recovery using a six-digit email code
- Secure access and rotating refresh-token storage in the iOS Keychain
- Session restoration at launch and server-side logout
- Google and Apple OAuth entry points through the system authentication browser
- Custom callback URL: `pause://auth-callback`
- Server-side account deletion

## Required Supabase dashboard configuration

These settings use credentials owned by the student and cannot safely be committed to Git.

### 1. URL Configuration

Open **Authentication → URL Configuration** and add this Redirect URL exactly:

```text
pause://auth-callback
```

### 2. Simple signup setting

Open **Authentication → Sign In / Providers → Email** and turn **Confirm email** off.

This lets a new user enter an email and password and begin immediately. It is appropriate for the controlled MVP demonstration, but email verification should be restored before a public launch. The future verification template is preserved in [`supabase/templates/confirmation.html`](../supabase/templates/confirmation.html).

### 3. Six-digit password-reset email

Open **Authentication → Emails → Templates → Reset password**.

- Subject: `Reset your Pause password`
- Replace the body with [`supabase/templates/recovery.html`](../supabase/templates/recovery.html).
- Confirm that the body contains `{{ .Token }}`.

For a classroom pilot, Supabase's default mail sender is sufficient but rate-limited. Configure a custom SMTP provider before a public launch.

### 4. Google login

1. In Google Auth Platform, configure the `openid`, email, and profile scopes.
2. Create a **Web application** OAuth client.
3. Add Supabase's callback URL: `https://zbfvjtxfvdlnjleozlid.supabase.co/auth/v1/callback`.
4. In **Supabase → Authentication → Sign In / Providers → Google**, enable Google and paste the client ID and client secret.
5. Keep the Google secret only in Supabase—never in Xcode, `Info.plist`, or Git.

### 5. Apple login

1. An Apple Developer Program membership is required.
2. Create an App ID for bundle ID `org.pauseproject.app` and enable Sign in with Apple.
3. Create a Services ID and associate it with that App ID.
4. Configure domain `zbfvjtxfvdlnjleozlid.supabase.co` and return URL `https://zbfvjtxfvdlnjleozlid.supabase.co/auth/v1/callback`.
5. Create an Apple signing key, then configure the Services ID and generated secret in **Supabase → Authentication → Sign In / Providers → Apple**.
6. Record a reminder to rotate the Apple OAuth secret before its six-month expiry.

## Social and AI backend

1. Migration `001_pause_social.sql` is applied to the linked project.
2. Edge Functions `ai-plan` and `delete-account` are deployed.
3. For a free classroom pilot, create a Groq API key and run `.tools/supabase secrets set GROQ_API_KEY=YOUR_KEY`. The function defaults to `openai/gpt-oss-20b`; override it with `GROQ_MODEL` if required. Alternatively set `OPENAI_API_KEY` and optionally `OPENAI_MODEL`.
4. Before inviting pilot users, verify with two separate accounts that row-level security prevents either account from reading the other's private data.

## Manual acceptance test (PAUSE_SOCIAL builds only)

The default app has no accounts and no onboarding; these steps apply only to a build with `PAUSE_SOCIAL` and a route to the parked account screens.

1. Delete Pause from the simulator to clear old prototype preferences, then reinstall.
2. Confirm the welcome screen appears and no app feature can be opened without authentication.
3. Create an account and confirm the app opens immediately.
4. Complete onboarding, log out, and log back in with the password.
5. Force-quit and relaunch; verify the session is restored.
6. Request a password reset, enter its code, set a new password, and log in with it.
7. Test Google and Apple individually after their provider dashboards are configured.

## Security release gate

Never add the OpenAI key, Supabase service-role key, Google client secret, Apple `.p8` key, or Apple client secret to this repository or the iOS app. Pause is a wellbeing tool—not a medical product—and must not claim to diagnose or treat addiction or mental-health conditions.
