# Next tasks

1. **T-005u, C13.11 (phase 4).** Compare an exact saved baseline with current scoped fingerprints. Report exact-byte changes and unchanged matches. Require comparable complete scope for additions and removals, with explicit partial or different-scope evidence.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
