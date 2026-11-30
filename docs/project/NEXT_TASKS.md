# Next tasks

1. **T-003q, C10, C02 and C06 (phase 2).** Compare a recorded v2 profile ID and exact version with effective project configuration in `feature plan`. Report known matches, mismatches and unknown values without changing active settings. Check exact SemVer labels, portable limits and unchanged v1 behavior.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
