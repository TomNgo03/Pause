# Live demo script (about 4 minutes)

**Setup before you go on stage**
- Use the iPhone 17 Pro simulator or a phone running the default build.
- Leave the device in light mode.
- Have at least one routine due, so Today shows "Ready for a quick check?". The starter "Check inhaler before leaving" works.
- Rehearse once. Every step below is also covered by `PauseUITests/DemoWalkthroughUITests`.
- The focus coach only learns after 10 sessions with a reflection. On a fresh phone, turn on **Preview with example sessions** on the focus screen in step 4. The suggestion is then clearly labelled "Example sessions, not yours", and Start is disabled so nothing is saved. Never present example data as your own.
- Print [docs/PITCH.md](PITCH.md) as a one-page handout for judges.

| Time | On screen | Say (in your own words) |
| --- | --- | --- |
| 0:00–0:20 | Today, top | "When you have asthma, forgetting your inhaler matters. My phone reminded me, but I swiped the reminders away like every other notification. Most apps compete for attention. I wanted one that gives attention back." |
| 0:20–0:40 | Today: mission card and the three pillars | "Pause has one promise: it suggests, explains why, and never decides for you or sends your data away. It does that in three ways: **Prepare**, **Focus** and **Reflect**." |
| 0:40–1:10 | **Prepare**: tap *Choose what to do* on the quick check | "A reminder here is a choice, not an order. I can do it now, pick a better moment, or say it's not needed today. 'Later' is a plan, not a failure. Afterwards it asks one question, not a score: did this help me feel prepared?" |
| 1:10–2:10 | **Focus**: *Plan a focus session*, set energy and difficulty, turn on *Preview with example sessions*, then tap *Why this recommendation?* | "Pause suggests a focus length for my time and energy. Tap *Why?*: this chart is how well each length is likely to fit, with how unsure the model is. These are the top reasons in plain words. And this line is what would change the suggestion. All of it comes from the same model that made the suggestion, an on-device learning algorithm called LinUCB, not from a chatbot. If I prefer another length, I just choose it. My choice wins." |
| 2:10–2:40 | **Smart Planner** with example assignments → *Compare plans* | "For assignments, the planner builds a schedule around deadlines, prerequisites and breaks, and an independent checker validates every plan." |
| 2:40–3:10 | **Reflect**: *What helped this week* on Today | "Instead of streaks, Pause shows what came up: notifications got in the way, and small steps helped. Patterns Pause noticed. I decide what they mean." |
| 3:10–3:50 | **Today → See our promises** | "Here is the proof. This live counter shows how many web requests Pause has made since it opened: zero. Everything it stores is listed with where it lives and how long it's kept, and I can delete it all." |
| 3:50–4:00 | Back to Today | "Pause gives your attention back." |

## Likely judge questions, with honest answers

- **Does it actually work for people?** "We haven't run a study yet. The learning algorithm beats a fixed 25-minute timer in a simulation with seven synthetic student profiles, but the gain is small, and simulated students aren't real people. A pilot with school and guardian approval is planned; research enrollment is off in this build."
- **Why not use ChatGPT to explain?** "Generated text can sound right and be wrong. Our explanations are computed from the model's own numbers, so they can't drift from what the model actually did."
- **Is it really offline?** "Yes. There is no account and no server in the default build. The live counter on the promises screen shows it, and an automated test fails if the app makes a request at launch."
- **What's the AI?** "A contextual bandit (LinUCB) that learns which focus length fits you from your optional reflections, plus an optional on-device Apple model for breaking a goal into steps, with a non-AI fallback."
- **Is it medical?** "No. Pause is a memory aid. It never diagnoses anything and never claims health outcomes."
- **What did you build versus the AI tools?** Answer from your own record in `AI_USAGE.md` and `CONTRIBUTIONS.md`. Fill those in honestly before the competition.
