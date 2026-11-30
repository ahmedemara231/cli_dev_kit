# Next tasks

1. **T-003n, C10 (phase 2).** Add `feature spec validate FILE` for an explicit draft and `feature spec validate SCOPE NAME` for an exact stored record. Reuse current schema parsing, bound reads, and report version and identity with requirement and acceptance counts. Verify malformed or unsafe input, mismatch between identity and path, and no writes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
