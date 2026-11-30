# Next tasks

1. **T-005f, C17 (phase 4).** Include resolved configured library and part files without public declarations in graph evidence. Verify exact path mapping, normal edges, declaration-free libraries and parts, and unchanged symbol lookup and legacy report input.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
