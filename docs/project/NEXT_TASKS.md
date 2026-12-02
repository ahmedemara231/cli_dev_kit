# Next tasks

1. **T-006g, C22 (active).** Run the configured localization CLI and actual Flutter generation and LTR/RTL widget acceptance on a synthetic project. The compiled DevKit checks passed with unchanged ARB files. Run Flutter 3.50.1 gen-l10n, analysis and the English and Arabic widget tests through the smoke runner.
2. **T-009e, C38.1, C38.4 and C38.5.** Reconcile remaining applicable dependency and native sources, then run the combined release guidance gate. T-009e5 and T-009e6 verified reviewed Xcode and CocoaPods source policy. Apple toolchain activation and runtime compatibility remain separate.
3. **T-011b, C52.1 and C52.2.** Export an exact installed profile and explicitly named project resources. Round-trip the exported bundle through the T-011a inspector and verify that existing or protected destinations are preserved. Future installation must recheck exact source and destination evidence.
4. Follow the full matrix for the bundle checkpoint and current source and native regressions.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
