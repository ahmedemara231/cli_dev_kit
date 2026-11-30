# Next tasks

1. **T-005b, C13/C17.** Implement and verify a deterministic scoped library graph with explicit outside-scope edges and cycles.
2. **T-008a, C38/C37.** Normalize stable Flutter release ranges from an explicit local archive snapshot and verify provenance and missing metadata.
3. **T-012b, §90:A.** Run activated DevKit end to end against the Flutter fixture and record actual analysis and widget results.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
