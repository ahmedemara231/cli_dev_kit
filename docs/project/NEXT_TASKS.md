# Next tasks

1. **T-003d, C06/C14/E32.** Verify opt-in architecture decision selection and context redaction for feature handoff. Run `dart test test/handoff_test.dart test/decisions_test.dart test/cli_workflow_test.dart test/mcp_cli_test.dart`.
2. **T-002c, C03/C14.** Verify bounded skill front matter reads. Run `dart test test/guidance_test.dart`.
3. **T-003c, C36/C32.** Record opt-in journal evidence for successful and interrupted owned creates. Verify changed, missing and unrecorded outputs.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
