# Next tasks

1. **T-001b, C11 and E25.** Correct the generated optional JSON field syntax that triggered `use_null_aware_elements` in Flutter 3.50.1 CI. Preserve omission of unset optional values and existing behavior. Verify with `dart test test/contracts_test.dart` and `dart run integration_test/flutter_smoke.dart --build-web` when Flutter is available. Inspect the current PR check results.
2. **T-002a, C02.** Expose read-only active and exact installed profile validation through `profile validate [ID VERSION]`, with clear errors and CLI regression coverage. Run `dart test test/profiles_test.dart test/cli_workflow_test.dart`.
3. **T-004a, C16.** Preserve effective OpenAPI path-parameter inheritance when diffing operation overrides. Run `dart test test/contract_catalog_test.dart test/contracts_test.dart`.
4. **T-002b, C03/C04 and E03.** Reconcile guidance, rule and root config validation with §§12–14 and select the first remaining bounded behavior with independent tests.

Run `dart analyze --fatal-infos` and review the scoped diff for each checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) for dependencies and [blockers](BLOCKERS.md) for unavailable inputs.
