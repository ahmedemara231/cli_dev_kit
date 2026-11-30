# Next tasks

1. **T-005ak, C13.27 (phase 4).** Preview merged dependency graph evidence for an eligible refresh from exact captured units and guarded selected reanalysis. Distinguish carried, currently resolved, and removed source units. Verify complete source membership, graph shape parity with an independent rebuild in a compatible fixture, and refusal when scoped evidence drifts.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
