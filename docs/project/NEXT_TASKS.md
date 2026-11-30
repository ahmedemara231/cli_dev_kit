# Next tasks

1. **T-003u, C04 and C28 (phase 1).** Add `rule explain ID` using the exact effective rule catalog and existing scoped evaluator. Return the selected definition, applicable findings and pending evidence without evaluating unrelated rules. Verify exact case, pinned overrides, manual evidence and no writes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
