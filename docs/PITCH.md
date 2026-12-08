# Pause: one-page pitch

**Pause gives your attention back. It suggests, explains why, and never decides for you or sends your data away.**

## The problem
Most phone apps compete for attention with streaks, badges and notifications. For a student with asthma, forgetting an inhaler matters, but plain reminders are easy to swipe away along with everything else. Focus apps add timers that guilt you when you stop. We wanted an app that **asks instead of nags**, **explains instead of dictates**, and **keeps everything on the phone**.

## What Pause does: three pillars

| | What you do | Why it's different |
| --- | --- | --- |
| **1 · Prepare** | Gentle check-ins for routines that matter (e.g. "Check inhaler before leaving") | Every check offers *now*, *a better moment* or *not needed today*. "Later" is a plan, not a failure. |
| **2 · Focus** | A focus block sized to your time, energy and task, plus a Smart Planner for assignments | An on-device learning model **explains every suggestion** and your own choice always wins. |
| **3 · Reflect** | "What helped this week" | Counts what came up, never a score: *"Patterns Pause noticed. You decide what they mean."* |

## The technology
- **Learning model (on device):** a LinUCB contextual bandit chooses among 6 focus lengths (10–45 min) using 13 bounded features (energy, task difficulty, time of day, recent history…). It learns only from optional reflections, weighs recent sessions more (discount 0.98), and uses a simple starter rule until it has 10 reflections.
- **Explainable by construction:** "Why this block?" shows a chart of expected fit and uncertainty for each length, the top reasons in plain words, and *what would change the suggestion*. All of these are **computed by re-running the same model**, never generated text, so they can't disagree with the decision.
- **Smart Planner:** three scheduling strategies (earliest deadline, priority, beam search) with an independent validator that checks every plan.
- **Engineering:** SwiftUI app with the model and scheduler in a platform-independent Swift package. A Python reference implementation is checked against the Swift one with a shared test fixture. CI runs on Linux and iOS.

## Ethics you can check, live
- **Live privacy check:** a counter shows how many web requests Pause has made since it opened. The default build shows **0**, and an automated test fails if launch makes one.
- **What Pause stores:** every kind of stored data, where it lives and how long it's kept, plus delete-all.
- **No account, cloud, ads or tracking. No streaks or guilt. No diagnosis.** Pause is a memory aid, not a medical device.
- **Accessible:** text scales to the largest accessibility sizes (tested automatically), charts have VoiceOver labels, and animations respect Reduce Motion.

## Honest evidence
- **Simulation only, no human results yet.** In a benchmark with 7 **synthetic** student profiles × 30 seeds, LinUCB averaged a reward of 0.566 versus 0.552 for a fixed 25-minute timer: a small, consistent gain (difference 0.014, approx. 95% interval 0.011–0.017). All 144 synthetic schedules passed validation.
- **Next step:** a small pilot with school and guardian approval. Research enrollment is switched off in this build until then.

## Try it
Open `Pause.xcodeproj` in Xcode 26 and run the **Pause** scheme on an iPhone simulator. No account, key or network is needed. On the focus screen, turn on **Preview with example sessions** to see a learned explanation immediately (clearly labelled example data, nothing saved). The demo path is in [`docs/DEMO_SCRIPT.md`](DEMO_SCRIPT.md).
