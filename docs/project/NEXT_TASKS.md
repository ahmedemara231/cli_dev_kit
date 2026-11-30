# Next tasks

1. **T-005z, C13.16 (phase 4).** Persist eligible incremental refresh outcomes on explicit request. Preserve the original baseline and exact observed versus carried provenance. Verify protected paths, dry-run parity, bounded inspection, and refusal to persist blocked plans.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
