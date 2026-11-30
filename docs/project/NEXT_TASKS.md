# Next tasks

1. **T-005ag, C13.23 (phase 4).** Extend captured graph diffs with conditional directive shape deltas. Compare ordered conditions and targets independently of resolved edges. Verify legacy, partial coverage, line movement, and repeated directives.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
