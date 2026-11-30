# Next tasks

1. **T-003c, C36/C32.** Verify the new opt-in `make --journal` path and `transaction list|inspect`. Check error and interrupted states as listed in §88. Run `dart test test/create_journal_test.dart test/journal_cli_test.dart test/foundation_test.dart`.
2. **T-004b, C16.** Expose normalized effective parameter summaries for API operations. Never fetch external refs or emit credentials or examples.
3. **T-003e, C36/C25.** Build explicit conflict-aware recovery based on journal evidence and required approval, removing only proven operation-owned files.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
