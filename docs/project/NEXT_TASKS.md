# Next tasks

1. **T-001w, C01.9 (phase 1).** Handle terminal interruption while awaiting an init selection. Verify exit 130, no write and restoration of default signal behavior after the prompt.
2. Check the newer initialization matrix against the source revision of each checkpoint.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
