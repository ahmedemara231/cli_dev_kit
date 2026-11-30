# Next tasks

1. **T-005r, C13.8 (phase 4).** Add explicit changed-only dependency and analysis configuration invalidation. Use exact Git-visible project-level configuration paths. Verify changes with no Dart sources, removed inputs, ignored tooling-input limits, and stable existing source fingerprint evidence.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
