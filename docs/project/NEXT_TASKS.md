# Next tasks

1. **T-009c2b, C38.4 (ready).** Acquire and replay exact official Flutter and Dart change sources for explicit versions. Use T-009b transport, T-009c1 finding types and T-009c2a inventory. Verify exact Dart VERSION and SDK changelog evidence, Flutter release source handling, and explicit missing or unreviewed changes. T-009d follows for applicable native and package sources.
2. **T-002s, C02 (ready).** Export an exact local profile as an importable manifest and verify protected destinations, deterministic content and no active pin changes.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
