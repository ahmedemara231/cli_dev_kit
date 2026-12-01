# Next tasks

1. **T-001nb, C01.13 (phase 1, native CI pending).** Inspect the macOS runner for BSD metadata, owner/group/mode, atomic replacement, ACL rejection, lock contention, interruption and recovery. Fix and rerun failures before recording native verification.
2. **T-001nc, C01.13 (phase 1).** Implement and verify Windows replacement and native permission preservation. Reuse exact review and storage guards and test replacement, conflicts, inheritance and recovery on a Windows runner.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
