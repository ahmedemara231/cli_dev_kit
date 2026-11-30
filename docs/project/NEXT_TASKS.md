# Next tasks

1. **T-003y, C04 and C06 (phase 1).** Add exact managed version and verified project-relative manifest provenance to active rule reports and opt-in ADR link evidence. Keep inline rule output and existing selection behavior. Verify selected and unselected versions, case identity, missing records, and read-only output.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
