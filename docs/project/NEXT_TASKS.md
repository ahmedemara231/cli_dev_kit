# Next tasks

1. **T-002m, C02.1 (phase 1).** Bind candidate profile pin bytes to explicit digests, preserve existing configuration values and verify guarded application and private backup.
2. Check the newer initialization matrix against the source revision of each checkpoint.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
