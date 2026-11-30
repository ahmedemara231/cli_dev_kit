# Next tasks

1. **T-005l, C13 and C17 (phase 4).** Bind optional graph snapshots to observed local Git HEAD and scope cleanliness. Preserve snapshot compatibility and dry-run parity. Verify clean, dirty and non-Git evidence before using snapshots for historical impact.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
