# Next tasks

1. **T-009e4, C38.4 (ready).** Attach the exact Flutter 3.47.8 section from the later pinned official 3.47.9 changelog. Preserve the missing 3.47.8 tag section as original provenance. T-009e3 verified all six reviewed Flutter 3.50 SDK guide bodies. The combined T-009e gate still needs broader applicable package and native coverage.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. **T-006g, C22 (ready).** Run the configured localization CLI and actual Flutter generation and LTR/RTL widget acceptance on a synthetic project. T-006f verified the supported strict ARB parser and source/target placeholder compatibility.
4. Follow the full matrix for the current source and localization checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
