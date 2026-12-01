# Next tasks

1. **T-006g, C22 (active).** Run the configured localization CLI and actual Flutter generation and LTR/RTL widget acceptance on a synthetic project. The compiled DevKit checks passed with unchanged ARB files. Run Flutter 3.50.1 gen-l10n, analysis and the English and Arabic widget tests through the smoke runner.
2. **T-011a, C52 (ready).** Inspect an explicitly selected normalized local profile bundle before installation. Verify version, digest, scope and collisions.
3. **T-009e, C38.1, C38.4 and C38.5.** Reconcile remaining applicable dependency and native sources, then run the combined release guidance gate. T-009e5 and T-009e6 verified reviewed Xcode and CocoaPods source policy. Apple toolchain activation and runtime compatibility remain separate.
4. Follow the full matrix for the current source and native regression checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
