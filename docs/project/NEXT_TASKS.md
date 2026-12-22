# Next tasks

1. **T-006s, C22.19 (native CI pending).** Check all four jobs for the corrected receipt check after 5e62a4e. Linux replay and the manifest mutation regression passed.
2. **T-006t, C22.1.** Add read-only inspection for interrupted localization refreshes with original, refreshed, changed and missing output evidence. Preserve edits and keep recovery manual.
3. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Five Flutter patch rows, five Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Conventional app Kotlin aliases are verified as source declarations. The T-009e76 expanded gate verified all 30 native policy rows and real Flutter 3.50.1 and 3.50.2 Pub locks. Broader guidance, project applicability and the full capability closure remain open.
4. Check the native and Flutter CI matrices for T-006p through T-006s. The preceding full matrix passed at 6c254d2.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
