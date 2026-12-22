# Next tasks

1. **T-006k, C22.1 and C22.2 (in progress).** Confirm the corrected POSIX backup-mode assertion on exact-head CI for the source ARB addition. The Linux gates and real generated Flutter accessor passed. T-006j verified direct blank/source-identical candidate reporting.
2. **T-006m, C22.14 (in progress).** Confirm the publication checkpoint in real Flutter and exact-head CI, including post-write verification and interrupted receipts. T-006l passed the isolated real-SDK preview gate.
3. **T-006n, C22.1 (in progress).** Confirm the scoped hardcoded Flutter audit in the real Flutter fixture and CI. Focused CLI and analyzer fixtures passed.
4. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Five Flutter patch rows, five Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Conventional app Kotlin aliases are verified as source declarations. The T-009e76 expanded gate verified all 30 native policy rows and real Flutter 3.50.1 and 3.50.2 Pub locks. Broader guidance, project applicability and the full capability closure remain open.
5. Follow the full matrix for the current checkpoint and native regressions. All four jobs passed for the corrected Flutter localization checkpoint at 7775517.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
