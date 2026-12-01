# Next tasks

1. **T-005ap, C13.32 (phase 4).** Accept a compatible saved incremental graph for guarded reanalysis, graph preview and persistence. Verify next-cycle graph parity, immediate input provenance, exact bounded historical inspection and unchanged default core capture paths.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
