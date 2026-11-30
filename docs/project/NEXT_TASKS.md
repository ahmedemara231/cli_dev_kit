# Next tasks

1. **T-006b, C04 and C28 (phase 1).** Add fast `validate --changed-only` using the existing Git worktree inventory. Evaluate protected paths against changed paths including rename sources and deletions. Restrict file-based checks to changed files, preserve project-wide required path invariants, and keep unavailable or incomplete Git evidence partial.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
