# Next tasks

1. **T-001nc3, C01.13 (phase 1, Windows regression).** Correct the post-publication permission mismatch by verifying the staged DACL before publication, then rerun the native suite. Verify strict NTFS replacement, equivalent owner/group/DACL, private recovery, lock contention and interruption before changing the requirement status.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
