# Next tasks

1. **T-005k, C13 and C17 (phase 4).** Add an opt-in versioned library graph snapshot through the existing core index workflow. Record resolved unit paths and edge kinds with bounded reads and stable digest. Preserve version 1 compatibility and leave historical impact matching for a following slice.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
