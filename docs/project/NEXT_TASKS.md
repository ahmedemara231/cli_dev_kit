# Next tasks

1. **T-008e, C37/C41 (phase 8).** Check a reviewed target in an isolated checkout using the T-008d read-only source assessment as input. Capture target SDK and dependency resolution, identify reachable platform checks and record unavailable checks explicitly. Use focused maintenance and CLI tests for any new plan evidence.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
