# Next tasks

1. **T-003e, C36/C25.** Implement read-only `transaction plan-recovery ID` with explicit confirmed, unconfirmed, modified, missing and unsafe evidence. Run `dart test test/create_journal_test.dart test/journal_cli_test.dart`.
2. **T-004c, C16/C21.** Generate deterministic schema-driven synthetic fixtures for supported response contracts. No live provider or production sample data.
3. **T-003f, C32/C36.** Reconcile recovery authority and verify durable ownership before any future apply.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
