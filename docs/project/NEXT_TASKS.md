# Next tasks

1. **T-001t, C01.2 (phase 1).** Compare a declared Dart SDK constraint with the running SDK during init. Keep malformed or unavailable evidence advisory and avoid invoking SDK launchers or changing configuration.
2. Review the broader matrix after the scoped Windows configuration gate and progress fixture correction. Record the exact job outcomes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
