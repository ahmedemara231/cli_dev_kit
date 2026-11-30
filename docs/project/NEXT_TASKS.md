# Next tasks

1. **T-008f, C37/C42 (phase 8).** Extend the read-only upgrade plan with static Android Gradle wrapper and AGP declarations checked against the pinned Flutter 3.50.1 checker from T-008e. Report unknown, dynamic, conflicting and unavailable evidence explicitly. Test supported Kotlin and Groovy metadata and fail-safe path behavior. Migration, KGP activation and native build verification remain pending.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
