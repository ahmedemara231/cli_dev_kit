# Next tasks

1. **T-009e6, C38.5 (ready).** Capture revision-pinned CocoaPods requirements and recommendation thresholds across the five reviewed releases. Establish applicable Apple declarations and remaining Swift Package Manager, installation and build evidence. T-009e5 completed Xcode thresholds and target planning.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. **T-006g, C22 (ready).** Run the configured localization CLI and actual Flutter generation and LTR/RTL widget acceptance on a synthetic project. T-006f verified the supported strict ARB parser and source/target placeholder compatibility.
4. Follow the full matrix for the current source and localization checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
