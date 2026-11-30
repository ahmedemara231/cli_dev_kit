# Next tasks

1. **T-003p, C10 and C36 (phase 2).** Implement explicit `feature spec migrate FILE OUTPUT` for v1 to v2. Create a candidate outside the active feature catalog, preserving requirements, related data and unknowns. Initialize both new fields to unknown. Verify preview parity, configured protections, existing output rejection and preservation of the original.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
