# Next tasks

1. **T-004b, C16.** Expose effective parameter summaries in `api operations`. Run `dart test test/contract_catalog_test.dart test/contracts_test.dart` and a CLI regression test.
2. **T-003e, C36/C25.** Add a conflict-aware recovery plan based on stable receipts and current hashes. Keep unconfirmed output untouched and validate public approval before destructive behavior.
3. **T-002d, E03/C01.** Implement discovery and explicit confirmation of configurable infrastructure roots during initialization without changing unattended defaults.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
