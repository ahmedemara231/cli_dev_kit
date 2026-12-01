# Next tasks

1. **T-009c, C38.4 (ready).** Match intervening Flutter and Dart releases to official versioned source evidence, classify reviewed changes and retain explicit gaps. Archive acquisition and offline replay were verified in T-009b.
2. **T-002s, C02 (ready).** Export an exact local profile as an importable manifest and verify protected destinations, deterministic content and no active pin changes.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
