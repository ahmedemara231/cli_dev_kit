# Next tasks

1. **T-002f, C03 (phase 1).** Add read-only `skill diff BEFORE AFTER` for exact project-local skill directories or manifest paths. Reuse manifest validation, scoped resource inventory and change hashing. Report metadata field names and relative changed resource paths without emitting contents. Set exit 4 for incomplete comparisons and test untrusted paths and limits. Prerequisite T-002e is locally verified.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
