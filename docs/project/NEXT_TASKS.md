# Next tasks

1. **T-003t, C12 and C03 (phase 2).** Add `template create OUTPUT --from-skills NAME --example PATH --replace NAME=LITERAL`. Select one exact Dart example in the skill's `examples/` directory through the active catalog or an explicit managed version. Reuse guarded extraction. Verify version selection, missing and unsafe paths, no input changes and golden generation.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
