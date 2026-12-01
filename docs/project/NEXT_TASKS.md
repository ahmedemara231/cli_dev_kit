# Next tasks

1. **T-005as, C13.35 (phase 4).** Capture bounded fingerprints for exact known analyzer inputs around an explicitly baseline-bound graph rebuild. Include project package config, manifests, lockfile, analysis options and DevKit configuration, with explicit absent and unavailable observations. Persist additive provenance, verify guarded input drift and historical reads, and keep default capture compatible.

Check GitHub CI for the source revisions in the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
