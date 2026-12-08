# Pause: A Privacy-Preserving Contextual Bandit Framework for Adaptive Student Focus Recommendations

## Abstract and introduction

Pause evaluates an on-device contextual bandit with voluntary intention and perceived-control feedback. The initial evaluation uses paired simulations with known synthetic reward functions. The research question is whether a constrained adaptive duration policy can outperform simpler policies under changing context and sparse feedback.

## Related work

Review disjoint LinUCB as described by [Li et al. (2010)](https://arxiv.org/abs/1003.0146). Review the design implications of [Klasnja et al. (2015)](https://pmc.ncbi.nlm.nih.gov/articles/PMC4732571/) for timing and burden of optional interventions. Extend the literature review before submitting any manuscript.

## System, methods and privacy

Use the [model card](ALGORITHM_DESIGN.md) and [reproducibility notes](REPRODUCIBILITY.md) to describe the behavioral representation, reward, scheduler, uncertainty explanations, consent and privacy boundaries. Predefine participant-level outcomes and protect research exports.

## Synthetic results

Use [summary.json](../research/results/summary.json), the checked-in experiment configuration and the scheduler CSV as the reporting record. The canonical measure is mean synthetic reward, with paired seed-level intervals and a known-oracle pseudo-regret. Report the duration policy comparison, missingness sensitivity and ablations alongside runtime, validation and workload comparisons.

## Human study methodology and findings

See [Pilot protocol](PILOT_PROTOCOL.md). Human findings are pending approval, enrollment and completed observations. Missing reflections, policy exposure and withdrawal must be reported separately.

## Discussion and conclusion

Discuss generalizability of synthetic results, carryover risks, self-report bias, differences between fixed and adaptive exposure, and how protected time and user overrides affect operational validity. Establish student, mentor, and AI contributions before author or submission claims.
