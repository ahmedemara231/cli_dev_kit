# Next tasks

1. **T-011f, C52.2, C52.6 and C52.7.** Preview and apply an exact commit-backed profile bundle through the existing receipt-first publication pipeline. Bind the commit, descriptor path, Git blob IDs and descriptor digest. Verify immutable source choice, safe retry, active selection preservation and separately reviewed profile update.
2. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Four Flutter patch rows, three Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Conventional app Kotlin aliases are verified as source declarations. Broader guidance, project applicability and the full closure gate remain open.
3. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
