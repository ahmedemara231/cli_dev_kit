# Next tasks

1. **T-003r, C10 and C32 (phase 2).** Bound expanded YAML text and normalized output for feature spec validation, import and migration. Reject alias amplification before repeated validation and ensure candidates satisfy the same reader limits. Verify quote escaping, repeated aliases, redaction and no writes on refusal.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
