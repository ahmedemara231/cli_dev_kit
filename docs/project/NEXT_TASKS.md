# Next tasks

1. **T-005c, C17.** Add symbol-directed reverse dependency reporting within the same indexed scope. Include direct, transitive, ambiguous and unknown cases.
2. **T-008b, C38/C37.** Attach local archive evidence to a read-only upgrade plan when the baseline, target, and architecture are known.
3. **T-003f, C36/C32.** Establish strong ownership evidence before any destructive recovery apply.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
