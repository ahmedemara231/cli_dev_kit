# Next tasks

1. **T-005y, C13.15 (phase 4).** Preview scoped incremental refresh from a clean captured Git baseline. Distinguish newly observed and carried evidence. Report dependent configuration changes, unavailable or partial provenance and incompatible scope before any persisted refresh.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
