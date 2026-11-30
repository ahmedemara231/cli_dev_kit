# Next tasks

1. **T-002c, C03/C14.** Verify bounded skill metadata reads. Run `dart test test/guidance_test.dart` and ensure metadata-only operations ignore unrelated body bytes.
2. **T-003c, C36/C32.** Integrate opt-in durable journal evidence for create-only commands. Verify interrupted, changed, unsafe and missing outputs.
3. **T-004b, C16.** Normalize operation URL parameters and their local overrides for import/inspection while preserving conservative reference policy.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
