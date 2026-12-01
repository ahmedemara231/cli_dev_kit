# Next tasks

1. **T-001nb, C01.13 (phase 1, native CI pending).** Inspect the macOS runner for BSD metadata, owner/group/mode, atomic replacement, ACL rejection, lock contention, interruption and recovery. Fix and rerun failures before recording native verification.
2. **T-001nc1, C01.13 (phase 1, native CI pending).** Verify file ID and volume across rename and refusal for missing entries, type mismatches, hard links and junctions on Windows.
3. **T-001nc2, C01.13 (phase 1, native CI pending).** Verify creation with a protected current-user-only DACL and reject broadening on the individual backup file.
4. **T-001nc3, C01.13 (phase 1, native CI pending).** Verify strict NTFS replacement, equivalent owner/group/DACL, private recovery ACL, lock contention and process interruption. Correct native failures and record evidence before changing the requirement status.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
