# Next tasks

1. **T-001h, C32.7 (phase 1).** Close the config show disclosure gap. Redact recognized credential fields, known credential shapes and credential-bearing links from human and JSON output while retaining environment references and normal configuration fields. Verify nested values, read-only behavior and unmodified command validation.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
