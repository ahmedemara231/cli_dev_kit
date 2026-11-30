# Next tasks

1. **T-005j, C17 (phase 4).** Add an explicit base commit for Git impact. Compare a validated local commit with HEAD, scope changed paths to the project, preserve rename and removal evidence, and keep committed and working-tree inputs distinct. Verify nested scope and unavailable or invalid refs.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
