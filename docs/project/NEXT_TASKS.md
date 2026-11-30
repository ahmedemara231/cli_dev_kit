# Next tasks

1. **T-002e, C03/C14 (phase 1).** Extend `skill inspect NAME` with an explicit metadata-only resource inventory for standard local skill directories under the same validated manifest root. Test deterministic traversal, symlink and resource bounds, plus default CLI regression. Keep script execution, body injection and external reference retrieval outside this slice. Prerequisite T-002c is verified.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
