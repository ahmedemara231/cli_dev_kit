# Next tasks

1. **T-003ac, C06.12 (native CI pending).** Inspect native atomic publication and concurrent CLI evidence. Then run the T-003ad acceptance review. T-002r can run while the native gate is pending.
2. **T-002r, C02.1 (phase 1).** Create a local profile manifest explicitly through the create-only pipeline. Verify catalog validation, protected and existing target refusal and matching dry-run evidence.
3. Follow the full matrix for the recent profile updates and SDK constraint checkpoints.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
