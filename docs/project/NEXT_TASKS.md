# Next tasks

1. **T-005aa, C13.17 (phase 4).** Implement compact `inspect project` from existing scoped Dart discovery. Verify normalized scope, distinct resolved library/source/declaration counts, partial or unavailable coverage and no raw source bodies.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
