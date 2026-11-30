# Next tasks

1. **T-005d, C17 (phase 4).** Add `impact --git-diff` using scoped local Git paths and the existing indexed reverse library graph. Report affected indexed libraries, direct and indirect importers, and uncovered or removed paths. Verify a nested project, unavailable inventory, a clean tree and the existing symbol lookup.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
