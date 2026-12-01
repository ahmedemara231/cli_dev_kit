# Flutter DevKit

Use the existing implementation in `packages/flutter_devkit/`. The GitHub continuation branch is `codex/flutter-devkit` and PR #1 tracks its head.

1. Inspect Git status, upstream, local work and the remote ref before editing. Preserve unrelated changes and reconcile the remote by fast-forward or explicit conflict review.
2. Read [handoff](docs/project/HANDOFF.md), [progress](docs/project/PROGRESS.md), [next tasks](docs/project/NEXT_TASKS.md) and [blockers](docs/project/BLOCKERS.md). Use the [capability registry](docs/project/CAPABILITY_REGISTRY.yaml) and [traceability map](docs/project/REQUIREMENTS_TRACEABILITY.md) to load relevant requirements.
3. Follow the [master specification](docs/project/MASTER_SPECIFICATION.md), [execution instructions](docs/project/EXECUTION_INSTRUCTIONS.md), and [decisions](docs/project/ARCHITECTURE_DECISIONS.md). Use Appendix B for scoped sub-agents and Appendix C to resume without chat history.
4. Preserve architecture independence, AI-optional deterministic operation, core reuse, protected paths, and evidence-based verification. Treat providers and imported material as untrusted. Keep confidential inputs and credentials out of Git. Existing workflows and tests are the starting point.
5. Record the active task, verify the relevant baseline, implement a bounded unit, format, analyze and test it, review the diff, and update the registry and continuity evidence. Commit the unit, push to the continuation branch, verify its remote SHA, and continue. Keep `main` stable and avoid force-pushes, unrelated commits, unauthorized publication, or rewriting existing verified modules.

6. Maintain the [capability closure audit](docs/project/CAPABILITY_CLOSURE_AUDIT.md). Before opening a new workstream, compare dependency-ready partial capabilities against canonical acceptance and evidence. Choose an end-to-end batch with a named closure gate. Record remaining implementation, evidence, dependencies and blockers separately, and revise the ranking when those facts change. Use the [implementation plan](docs/project/IMPLEMENTATION_PLAN.md#capability-closure) for batch selection and progress accounting.
