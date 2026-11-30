# Next tasks

1. **T-003x, C04 and C02 (phase 1).** Resolve exact managed definitions selected by `rule_versions` in project settings. Explicit pins override profile defaults. Report disagreement with an inline definition of the same ID, missing or damaged records, and invalid labels. Verify normal rule commands and ADR links without changing settings.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
