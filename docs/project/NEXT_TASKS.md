# Next tasks

1. **T-005al, C13.28 (phase 4).** Persist eligible incremental graph previews as exact immutable evidence and expose bounded historical inspection. Reuse protected create planning and preserve the base graph, source refresh and carry provenance. Verify dry-run digest parity, blocked writes, malformed records and independence from current configuration.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
