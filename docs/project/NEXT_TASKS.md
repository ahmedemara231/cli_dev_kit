# Next tasks

1. **T-009e77, C38.5, C38.33 and C38.42.** Attach a read-only candidate lockfile comparison to an explicit Flutter target without requiring a selected package interval. Verify actual paired locks, available SDK constraints, and explicit missing package evidence.
2. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Five Flutter patch rows, five Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Conventional app Kotlin aliases are verified as source declarations. The T-009e76 expanded gate verified all 30 native policy rows and real Flutter 3.50.1 and 3.50.2 Pub locks. Broader guidance, project applicability and the full capability closure remain open.
3. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
