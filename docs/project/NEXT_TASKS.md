# Next tasks

1. **T-002b, C03/C04.** Verify and checkpoint read-only `skill inspect`, `skill validate` and `rule inspect`. Run `dart test test/guidance_test.dart test/cli_workflow_test.dart`.
2. **T-003a, C06.** Implement versioned, create-only local ADR storage and query with CLI tests. See §61.
3. **T-003b, C36/C32.** Specify and verify a scoped owned-file journal and conflict-aware recovery against §88 before permitting multi-file mutation.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
