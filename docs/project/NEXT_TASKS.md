# Next tasks

1. **T-005aq, C13.33 (phase 4).** Resolve verified additions from an eligible saved source refresh alongside changed files and known dependents. Check path membership, expected fingerprints and complete scoped analyzer evidence. Verify combined added and removed paths, graph parity with a full rebuild, and no saved graph for incomplete additions.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
