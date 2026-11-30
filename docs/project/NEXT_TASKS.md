# Next tasks

1. **T-002h, C03 (phase 1).** Extend local installation with exact versioned storage and inspection. Use validated manifest metadata for a portable managed version identifier, allow two versions to coexist without changing active configuration, and preserve T-002g byte and write safeguards. Verify malformed versions, duplicate versions, and exact configured selection. Prerequisite T-002g passed the local gate.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
