# Next tasks

1. **T-006af, C22.32 (ready).** Compare report-bearing receipts and support single-locale refresh while the report stays byte-identical. Verify report drift and change refusal and scoped recovery evidence.
2. **T-006aa, C22.27 (verified).** The complete matrix at [run 51229639300 at 148fcaa](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51229639300) includes the blank-token, backup and same-length stale input cases.
3. Corrected T-006s and T-006z passed the full compatible native and Flutter matrix in [run 51228271355 at 17a3e25](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51228271355).
4. **T-009e, C38.1, C38.4 and C38.5.** The first combined gate at 63312c8 verified explicit missing cases. Five Flutter patch rows, five Dart patch rows and the exact Dart 3.14.0 changelog now have reconciled line evidence. Flutter 3.50.0 exact note classification is verified. Conventional app Kotlin aliases are verified as source declarations. The T-009e76 expanded gate verified all 30 native policy rows and real Flutter 3.50.1 and 3.50.2 Pub locks. Broader guidance, project applicability and the full capability closure remain open.
5. All four jobs passed at 6b688b6. Ubuntu, Windows and Flutter passed at 88af002. Check exact subsequent runs.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
