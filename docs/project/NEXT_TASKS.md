# Next tasks

1. **T-005q, C13.7 (phase 4).** Add read-only `index --changed-only` evidence for incremental refresh. Use exact local Git paths in configured Dart scope, bounded fingerprints for current files and explicit removal, unsafe and unavailable evidence. Preserve source files and Git state.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
