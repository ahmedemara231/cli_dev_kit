# Next tasks

1. **T-005ai, C13.25 (phase 4).** Plan resolved index invalidation from an explicit persisted source refresh and exact base graph. Validate base digest, roots and clean Git provenance. Map changed and removed source paths to resolved libraries and transitive importers and exporters. Report new or unmapped files and incomplete coverage without claiming a refreshed graph.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
