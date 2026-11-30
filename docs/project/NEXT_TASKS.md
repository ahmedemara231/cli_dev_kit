# Next tasks

1. **T-005g, C17 (phase 4).** Record resolved Dart export edges in the scoped graph. Keep import and export edge evidence distinguishable. Include both in reverse impact, test candidates and cycle traversal. Verify barrel re-exports, external endpoints and legacy graph input.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
