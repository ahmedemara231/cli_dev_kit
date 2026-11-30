# Next tasks

1. **T-003a, C06.** Verify and checkpoint ADR storage and queries. Run `dart test test/decisions_test.dart test/decision_cli_test.dart`.
2. **T-001e, §90 and §98.** Verify the Web compilation and output in T-001d and record CI and local results.
3. **T-002c, C03/C14.** Bound skill manifest front matter by reading only the metadata prefix.
4. **T-003c, C36/C32.** Add durable owned-file change evidence under §88.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
