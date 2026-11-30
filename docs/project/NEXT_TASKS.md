# Next tasks

1. **T-003s, C12 and C11 (phase 2).** Add developer-guided template extraction from one selected project-local Dart file. Require exact literal replacement selections and a new output path. Verify bounded reads, credential checks, protected paths, dry-run parity and a generator golden round trip.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
