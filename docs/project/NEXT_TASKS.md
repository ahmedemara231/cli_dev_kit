# Next tasks

1. **T-001i, C01.8 (phase 1).** Implement applicable quiet, verbose and color controls. Keep JSON results parseable and stdio protocol traffic separate, preserve mandatory prompts and errors, and verify control behavior on terminals and redirected streams.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
