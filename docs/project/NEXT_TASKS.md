# Next tasks

1. **T-005ao, C13.31 (phase 4).** Accept an explicit compatible saved incremental graph as the base for the next resolved refresh plan. Verify its linked source refresh digest and equivalence to the new plan’s exact source baseline. Retain known affected library candidates, source and graph provenance, legacy core capture behavior and live-source independence.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
