# Next tasks

1. **T-004a, C16.** Verify and checkpoint `api diff` effective path-parameter inheritance. Run `dart test test/contract_catalog_test.dart test/contracts_test.dart`.
2. **T-001c, C36/C47 and E25.** Record PR matrix results and `dart run integration_test/flutter_smoke.dart --build-web` on Flutter 3.50.1. Address remaining regressions.
3. **T-002b, C03/C04 and E03.** Reconcile guidance and root config validation with §§12–14 and implement the next bounded improvement.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
