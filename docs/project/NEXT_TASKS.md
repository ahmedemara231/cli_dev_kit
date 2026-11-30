# Next tasks

1. **T-005n, C17.12 (phase 4).** Report opt-in public declaration candidates for current Git changed paths using exact indexed source locations. Verify qualified identity, deterministic order, coverage for files with zero known declarations, and unchanged default and historical reports.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
