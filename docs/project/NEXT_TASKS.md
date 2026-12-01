# Next tasks

1. **T-005an, C13.30 (phase 4).** Verify an explicit saved resolved refresh against its referenced source refresh and a candidate source baseline for the next cycle. Check exact refresh digest, clean target revision, roots, complete graph membership and source fingerprints. Keep exact historical reads independent of current configuration and source.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
