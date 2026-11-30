# Next tasks

1. **T-003a, C06.** Wire and verify versioned ADR CLI storage and queries. Run `dart test test/decisions_test.dart test/decision_cli_test.dart`.
2. **T-002c, C03/C14.** Bound skill front matter reads and preserve exact scoping without reading arbitrary skill bodies.
3. **T-003c, C36/C32.** Add durable owned-file change journaling and conflict-aware evidence under §88.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
