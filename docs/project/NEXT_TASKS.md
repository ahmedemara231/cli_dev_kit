# Next tasks

1. **T-002b, C03/C04.** Verify and checkpoint offline `skill inspect`, `skill validate` and `rule inspect`. Run `dart test test/guidance_test.dart test/cli_workflow_test.dart`.
2. **T-003a, C06.** Implement versioned, create-only local ADR storage and query with CLI tests. See §61.
3. **T-003c, C36/C32.** Design a scoped journal providing durable evidence of owned creates and later conflict-aware recovery under §88.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
