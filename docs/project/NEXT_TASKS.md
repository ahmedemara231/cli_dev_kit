# Next tasks

1. **T-005at, C13.36 (phase 4).** Compare known analyzer inputs around incremental graph preview and save when the selected base graph has input evidence. Carry matching observations forward through derived graph records. Verify ignored drift, historical inspection and chaining, with existing legacy and selected-only behavior preserved.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
