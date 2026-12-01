# Next tasks

1. **T-002l, C02.1 (phase 1).** Preview explicit local profile selection. Reuse validated exact versions, effective settings and write protections. Verify proposed pins and unchanged project files.
2. Check the newer initialization matrix against the source revision of each checkpoint.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
