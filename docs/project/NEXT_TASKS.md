# Next tasks

1. **T-005b, C13/C17.** Build a resolved library dependency graph from configured core evidence. Keep unknown edges visible and scope cycle claims to indexed libraries.
2. **T-008a, C38/C37.** Normalize intervening stable Flutter releases using an explicit local official-format archive snapshot. Record exact input provenance and limitations.
3. **T-012a, §96.** Complete local activation, outside-checkout generation, and final regression evidence from source revision.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
