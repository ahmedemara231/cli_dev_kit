# Next tasks

1. **T-005v, C13.12 (phase 4).** Add changed-only comparison for one explicit source baseline. Compare exact Git-visible candidates without traversing unaffected sources. Preserve known configuration invalidation and partial coverage evidence, and keep the default full-scope comparison.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
