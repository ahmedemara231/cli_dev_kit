# Next tasks

1. **T-004e, C16/C11.** Support reviewed local references and nested DTO fields without weakening schema validation.
2. **T-007b, C23/E22.** Define versioned optional provider capability contracts while preserving the deterministic CLI and scoped MCP path.
3. **T-008e, C37/C41.** Check verified dependency and platform requirements for a reviewed target using an isolated checkout. Preserve pending status where evidence is unavailable.

Run `dart analyze --fatal-infos` and review the scoped diff for every checkpoint. Work from `packages/flutter_devkit/`. See [the plan](IMPLEMENTATION_PLAN.md) and [blockers](BLOCKERS.md).
