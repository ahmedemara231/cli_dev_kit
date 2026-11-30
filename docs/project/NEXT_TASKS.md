# Next tasks

1. **T-005i, C17 (phase 4).** Report conditional import and export alternatives separately from the active resolved graph. Keep unresolved and unselected targets explicit. Verify conditional branches, source evidence, stable ordering and path redaction without claiming platform or runtime coverage.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
