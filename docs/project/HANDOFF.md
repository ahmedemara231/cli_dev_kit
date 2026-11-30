# Continuation handoff

Resume from [`codex/flutter-devkit`](https://github.com/ahmedemara231/cli_dev_kit/tree/codex/flutter-devkit), tracked by [PR #1](https://github.com/ahmedemara231/cli_dev_kit/pull/1). Compare the head with `git ls-remote origin refs/heads/codex/flutter-devkit refs/pull/1/head`. T-000 is `c1cf06c`. The latest checkpoint subject names its task.

Resume at T-003y in phase 1, managed rule provenance in active rule and ADR evidence. T-003u through T-003x added scoped rule explanation, managed installation, inspection, bounded inventory and explicit version pinning. T-003s and T-003t added guarded template extraction and skill-based creation. See [progress](PROGRESS.md) for earlier work and the three measurements. Scenario A and Linux activation are verified in T-012b.

Read [Appendix C](MASTER_SPECIFICATION.md#appendix-c--cross-agent-continuation-protocol-second-account-or-new-session), [verification](VERIFICATION_REPORT.md), [blockers](BLOCKERS.md) and the [next-task queue](NEXT_TASKS.md). Work in `packages/flutter_devkit/`. Keep the Flutter starter, separate confidential inputs, and `main` outside this work. The owner approved public persistence of the complete specification and execution instructions on this implementation branch.

All four CI checks passed at `aa49632610a7fe621e159a6727ac19a64768a8d3`. T-003x passed format, fatal-info analysis and 53 scoped tests. The detached Flutter 3.50.1 starter still requires tracked lockfile migration and native Android and iOS runtime verification. See the [verification report](VERIFICATION_REPORT.md) and [blockers](BLOCKERS.md) for exact evidence and input requirements.
