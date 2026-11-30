# Next tasks

1. **T-002j, C03 (phase 1).** Implement `skill sync SOURCE` for exact project-local bundles. Reuse immutable managed-version installation and bounded byte comparison. Treat exact identical copies as unchanged and reject same-version byte conflicts before writes. Test new versions, no-op, dry-run, conflicts and unchanged active selection. T-002i passed the local gate.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
