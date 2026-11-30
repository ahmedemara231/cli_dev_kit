# Next tasks

1. **T-003o, C10, C02 and C14 (phase 2).** Accept feature specification schema v2 with explicit profile ID and exact profile version or unknown values. Preserve v1 validation and records. Verify mixed catalogs, malformed and future versions, and portable context disclosure and budgets. Use recorded profile values without inferring the active profile.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
