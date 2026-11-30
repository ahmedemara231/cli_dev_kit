# Next tasks

1. **T-005p, C13.6 (phase 4).** Compare two exact captured library graphs on request. Report node membership, source path and import and export edge deltas. Verify deterministic ordering, captured scope and partial coverage, legacy snapshots and unchanged default contract diffs.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
