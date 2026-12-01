# Next tasks

1. **T-009e3, C38.4 (ready).** Attach exact pinned individual Flutter 3.50 migration guides to the reviewed series index. Verify source version and scope, replay, and missing linked guide evidence. **T-009e4** follows with a pinned supplemental Flutter 3.47.8 note from the later official changelog. T-009e2 verified live index and exact announcement capture. The combined T-009e gate still needs broader applicable package and native coverage.
2. **T-011a, C52 (next independent bundle slice).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions. T-002s is complete.
3. **T-006f, C22 (ready).** Reuse the configured Flutter ARB inventory to validate ICU message syntax and source/target placeholder compatibility without writing translations. T-006e completed the inventory, missing and duplicate key gate.
4. Follow the full matrix for the current source and localization checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
