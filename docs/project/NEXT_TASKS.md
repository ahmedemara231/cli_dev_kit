# Next tasks

1. **T-005au, C13.37 (phase 4).** Add opt-in live comparison of recorded known analyzer inputs in core graph and saved incremental graph inspection. Report changed, added, removed and unavailable paths separately. Verify historical-only behavior, legacy missing evidence, and independence from Git checks.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
