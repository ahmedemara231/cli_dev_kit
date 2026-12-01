# Next tasks

1. **T-001nb, C01.13 (phase 1).** Extend the shared guarded writer to macOS. Verify BSD metadata operations, owner/group/mode, same-filesystem replacement, lock contention and retained recovery with GitHub Actions before treating macOS as verified.
2. **T-001nc, C01.13 (phase 1).** Implement and verify Windows replacement and native permission preservation. Reuse exact review and storage guards and test replacement, conflicts, inheritance and recovery on a Windows runner.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
