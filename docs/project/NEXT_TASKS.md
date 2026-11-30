# Next tasks

1. **T-005ab, C13.18 (phase 4).** Implement compact exact public symbol and class lookup. Reuse scoped resolved discovery and qualified identities. Verify duplicate name disambiguation, missing and partial evidence, and private and out-of-scope exclusions.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
