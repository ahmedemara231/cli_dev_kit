# Next tasks

1. **T-001f, C01.6 (phase 1).** Add bounded Flutter SDK cache and project pin evidence to `doctor` using the observations already used by upgrade planning. Preserve launcher fields and report unreadable, inconsistent or unavailable evidence explicitly. Verify the normal CLI entry point, offline no-launch behavior and existing upgrade behavior.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
