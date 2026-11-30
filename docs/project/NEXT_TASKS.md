# Next tasks

1. **T-003m, C12 and C11 (phase 2).** Inspect and validate a template selected by exact effective generator ID. Reuse catalog selection and path checks. Inspect gives metadata only. Validate checks bounded source and declared placeholder names without rendering or disclosing contents. Verify missing or invalid input, profile overrides, and no writes.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
