# Next tasks

1. **T-005s, C13.9 (phase 4).** Implement the initial read-only `index` inventory. Reuse the bounded fingerprint service across configured Dart roots without requiring Git changes. Verify deterministic scope, overlapping roots, traversal and file limits, protected paths and operation outside Git.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
