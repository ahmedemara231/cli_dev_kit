# Next tasks

1. **T-005ah, C13.24 (phase 4).** Add exact compact path inspection for resolved files from configured or explicitly captured roots. Include declaration-free units, part-to-library identity, partial evidence, and guarded historical lookup. Verify scoped path validation and normal CLI behavior.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
