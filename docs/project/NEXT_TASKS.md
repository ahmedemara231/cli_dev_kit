# Next tasks

1. **T-005h, C17 (phase 4).** Include resolved project-local import targets outside package URI space. Use stable project-relative library identities. Verify indexed and outside-root endpoints, retained package and Dart edges, redaction, and impact through local test support libraries.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
