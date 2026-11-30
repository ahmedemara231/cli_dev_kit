# Next tasks

1. **T-007b, C23/E22 (phase 6 contract slice, with E22 in phase 3).** Use the existing CLI dispatch and public Dart library to expose a versioned adapter capability report and a side-effect-free preflight. Require explicit distinction between declared support and observed readiness. Verify no-AI, offline, redaction and existing MCP scope. T-001 baseline is available. Real adapter integration remains gated by E14/E19.
2. **T-008e, C37/C41.** Check verified dependency and platform requirements for a reviewed target using an isolated checkout. Preserve pending status where evidence is unavailable.

T-004e Flutter and cross-platform verification is pending the GitHub check for its source commit. Check the [verification report](VERIFICATION_REPORT.md).

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
