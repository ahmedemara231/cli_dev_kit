# Next tasks

1. **T-002a, C02.** Verify and checkpoint `profile validate [ID VERSION]`. Run `dart test test/profiles_test.dart test/cli_workflow_test.dart`.
2. **T-004a, C16.** Verify and checkpoint operation parameter override handling in `api diff`. Run `dart test test/contract_catalog_test.dart test/contracts_test.dart`.
3. **T-001c, C36/C47 and E25.** Record current PR matrix results and `dart run integration_test/flutter_smoke.dart --build-web` on Flutter 3.50.1. Address remaining regressions before expanding scope.
4. **T-002b, C03/C04 and E03.** Reconcile guidance and root config validation with §§12–14 and implement a bounded improvement.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
