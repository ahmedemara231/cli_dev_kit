# Next tasks

1. **T-002i, C03 (phase 1).** Add bounded listing of managed versions and exact version validation through the existing `skill list` and `skill validate` commands. Reuse T-002h identity checks, preserve active inventory and verify malformed, partial and linked records. Keep synchronization and active selection changes independent. T-002h passed the local gate.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
