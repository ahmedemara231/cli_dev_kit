# Next tasks

1. **T-005af, C13.22 (phase 4).** Persist scoped conditional import and export declarations in new graph captures. Reuse existing declared evidence normalization. Preserve older snapshot reads and distinguish unavailable from captured empty evidence. Verify guarded capture, historical reads and malformed input rejection.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
