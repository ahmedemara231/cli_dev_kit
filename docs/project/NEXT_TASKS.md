# Next tasks

1. **T-001k, C01.10 (phase 1).** Release CLI-owned subprocess pipes on Git timeout, retaining the existing unavailable diagnostics. Verify normal Git evidence, a child retaining inherited output handles, and prompt exit of an isolated process.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
