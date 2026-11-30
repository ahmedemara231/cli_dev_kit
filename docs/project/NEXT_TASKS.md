# Next tasks

1. **T-005e, C17 (phase 4).** Report indexed affected test candidates for symbol and Git impact. Distinguish changed tests, direct and indirect test imports, and coverage gaps when tests fall outside configured roots. Verify declared paths, existing import groups and the distinction between candidates and executed tests.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
