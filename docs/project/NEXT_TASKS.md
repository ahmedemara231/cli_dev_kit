# Next tasks

1. **T-009e, C38.1, C38.4 and C38.5 (active).** Run the combined SDK, package and native source inspection and plan with matched and missing evidence. Exact Android Gradle and AGP, Apple Xcode and CocoaPods, Windows Visual Studio and stock Linux desktop template policies are verified individually. Reconcile remaining applicability and source gaps before recording the C38 acceptance decision.
2. **T-006i, C22.1.** Detect potential unused messages from an explicitly selected Dart scope and verified generated accessor references. Preserve files and report unresolved and out-of-scope usage limits.
3. **T-011b, C52.1 and C52.2.** Export an exact installed profile and explicitly named project resources. Round-trip the exported bundle through the T-011a inspector and verify that existing or protected destinations are preserved. Future installation must recheck exact source and destination evidence.
4. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
