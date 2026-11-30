# Next tasks

1. **T-005a, C05/E04.** Verify `architecture discover` as a read-only report separating scoped observations, additional evidence needs, and tentative conventions. Test `test/architecture_test.dart` and CLI.
2. **T-005b, C13/C17.** Extend the scoped resolved dependency graph and affected-code reporting, using actual analyzer evidence and disclosed resolution limitations.
3. **T-004d, C21.** Extend fixture scenarios and integrate schema previews after establishing a reviewed schema provenance path.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
