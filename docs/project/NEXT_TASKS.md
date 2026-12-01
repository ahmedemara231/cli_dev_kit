# Next tasks

1. **T-001n, C01.13 (phase 1).** Apply a reviewed configuration edit using exact active and candidate SHA-256 approval preconditions. Revalidate effective protections and settings, serialize cooperating edits, and implement bounded staging and recoverable replacement for verified platforms. Start with the shared review precondition and writer lock. Verify stale approvals, protected paths, competing updates, interruption and permissions before enabling apply on each platform.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
