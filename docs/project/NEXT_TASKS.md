# Next tasks

1. **T-003v, C04 and C32 (phase 1).** Add create-only `rule add FILE` for a versioned local rule manifest. Reuse existing rule validation and exact semantic versions. Store records separately from active rules. Check preview parity, protected paths, path-safe storage identity, malformed manifests and existing version conflicts.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
