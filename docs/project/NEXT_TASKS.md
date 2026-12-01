# Next tasks

1. **T-001l, C01.11 (phase 1).** Reuse active configuration validation for an explicitly selected local candidate with `config validate --file PATH`. Check schema and effective profiles and rules. Verify redacted invalid or unsafe paths, active config independence and no writes. This prepares the validation step for config editing.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
