# Next tasks

1. **T-005o, C13.5 (phase 4).** Compare stored graph Git provenance with the current scoped Git observation on request. Verify exact clean match, dirty scope, changed HEAD and missing evidence. Keep default snapshot inspection independent of current configuration and avoid rebuilding the graph.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
