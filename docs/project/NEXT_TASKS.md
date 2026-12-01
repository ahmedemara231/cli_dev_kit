# Next tasks

1. **T-002k, C02 (phase 1).** Implement read-only diff for exact installed profile versions. Compare validated fields and named generators and rules without exposing contents or changing active configuration.
2. Check the newer initialization matrix against the source revision of each checkpoint.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
