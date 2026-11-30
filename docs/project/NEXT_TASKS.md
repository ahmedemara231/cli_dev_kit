# Next tasks

1. **T-005ad, C13.20 (phase 4).** Route explicit configured resolved rebuild through `index --rebuild` with an optional guarded core graph snapshot. Reuse the existing format and Git observation. Verify coverage, dry-run parity, protected paths, and compatibility with initial and changed-only inventories.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
