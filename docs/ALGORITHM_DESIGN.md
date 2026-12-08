# Algorithm design and model card

## Research questions

Compare fixed, transparent rule-based and adaptive recommendations on intention completion. Explore whether inspectable feedback and optional interventions improve comprehension and perceived control. Evaluate local execution, robustness, adaptation speed and missed feedback separately from usability.

## Learning model

Actions are 10, 15, 20, 25, 35 or 45 minutes. Filter by available time including the requested rest buffer. The baseline combines stated energy and task difficulty with a median from sufficient prior successful intentions. The default uses rules until ten eligible observations exist. Fixed 25, epsilon-greedy and non-contextual UCB provide comparison policies.

The disjoint LinUCB arm uses A = I + Σ(w xxᵀ) and b = Σ(w rx), with decay 0.98 by observation age within each arm. The score is xᵀ solve(A, b) + 0.65 √(xᵀ solve(A, x)). The production solver uses Cholesky factorization and triangular solves. Every numeric explanation comes from the actual arm coefficients multiplied by its features. The bonus expresses uncertainty on the model’s scale.

The schema includes normalized available time, energy and difficulty, hour and weekday sine/cosine, three category indicators, a recent reward EWMA and an explicit history indicator. History excludes future records and previous sessions where learning was disabled. The bounded journal limits reconstruction cost to O(Nd² + Kd³) for N retained records, K eligible actions and d features.

Reward weights are 0.45 intention completion, 0.25 perceived control, 0.15 duration suitability and 0.15 helpfulness. Renormalize over valid measures with at least 0.25 total mass. Changed and extended blocks cannot train the chosen arm. A user-ended short session can teach the model when the planned duration was accepted and meaningful feedback was given.

## Scheduling

Tasks form a directed prerequisite graph. Removing zero-prerequisite vertices exposes cycles. Baselines dispatch by earliest deadline or priority. The balanced alternative explores up to 12 partial schedules at each expansion and tries short, preferred and long admissible blocks. Independent validation checks windows, protected time, workload, minimum breaks, task boundaries and completion of each prerequisite.

The objective combines normalized unscheduled priority effort, weighted lateness, switching, duration mismatch and fragmentation. Deadlines are soft and late blocks are flagged. The UI plans one calendar day at a time. The solver uses up to seven 1440-minute days on its minute grid. The daily UI is based on elapsed minutes since local midnight and has no special daylight-saving adjustment. Search is bounded and can leave feasible work unscheduled. The exact benchmark enumerates small unsplittable cases on a five-minute grid.

## Intended use and limits

The policies recommend optional study durations. They model voluntary feedback and cannot diagnose health, infer traits or predict academic success. Self-selection, sparse feedback and changes in routine affect estimates. Reflection tags use a small English phrase lexicon with simple negation and abstention. Its matches are suggestions a user can remove; their counts are not calibrated probabilities. Its current tests use authored examples and do not establish accuracy on student writing.

Reference: Li, Chu, Langford and Schapire (2010), [A Contextual-Bandit Approach to Personalized News Article Recommendation](https://arxiv.org/abs/1003.0146). Pause adapts the published algorithm to a different context, action space and feedback design.
