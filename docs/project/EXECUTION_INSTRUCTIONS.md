# Flutter DevKit — Master Execution & Continuity Instructions

1. Repository and Master Specification

GitHub Repository:
https://github.com/ahmedemara231/cli_dev_kit

Use the persisted [Flutter DevKit Master Implementation Specification V3](MASTER_SPECIFICATION.md) and its approved appendices. On continuation, follow Appendix C and load the relevant sections and cross-cutting requirements for each task.

Use the connected GitHub repository as the primary workspace and persistent source of truth.

Implement the complete agreed product scope, including all 100 sections and all 88 capability groups.

Preserve all agreed requirements, architectural decisions, constraints, and acceptance criteria.

2. Highest Priority — Push Existing Local Work First

My Codex usage limit may be exhausted unexpectedly, and implementation may continue from another Codex account.

Before starting any new implementation, planning, or substantial research:

1. Inspect the current Git status.
2. Identify the active branch and remote tracking branch. Check the relevant GitHub refs, recent commits and outstanding pull requests.
3. Identify existing uncommitted changes and unpushed commits.
4. Review and preserve existing implementation work.
5. Update the relevant progress and handoff documents.
6. Create a scoped checkpoint commit for existing authorized implementation changes.
7. Push the checkpoint to the authorized GitHub implementation branch.
8. Verify that the checkpoint is actually available remotely.
9. Safely synchronize with the latest remote state.

Do not overwrite, discard, or automatically commit unrelated user changes.

If incomplete implementation exists locally, preserve it as a clearly documented work-in-progress checkpoint on the implementation branch.

Do not wait for the current feature to be fully implemented before preserving its progress.

If direct pushing is unavailable, use the supported Codex branch or pull request workflow.

If remote persistence is blocked, explicitly report the blocker and prioritize resolving it before accumulating additional implementation changes.

Never force-push.

3. Persistent Cross-Account Continuity

Before substantial product implementation, establish the persistent continuity infrastructure defined in the master specification.

Create and maintain:

* AGENTS.md
* docs/project/MASTER_SPECIFICATION.md
* docs/project/IMPLEMENTATION_PLAN.md
* docs/project/CAPABILITY_REGISTRY.yaml
* docs/project/PROGRESS.md
* docs/project/NEXT_TASKS.md
* docs/project/HANDOFF.md
* docs/project/ARCHITECTURE_DECISIONS.md
* docs/project/VERIFICATION_REPORT.md
* docs/project/BLOCKERS.md
* docs/project/CHANGE_HISTORY.md
* docs/project/COMMAND_REGISTRY.md
* docs/project/REQUIREMENTS_TRACEABILITY.md

Persist the complete attached master specification and these execution instructions inside the repository.

If these files already exist, reconcile and update them instead of recreating them.

Track all 88 capability identifiers individually, including their implementation status, dependencies, acceptance criteria, implementation paths, tests, verification evidence, limitations, and remaining requirements.

The repository must contain enough information for another AI agent or Codex account to resume implementation without access to previous conversations.

Persist and verify the initial continuity checkpoint remotely before substantial implementation.

### Capability closure and progress accounting

After preserving local work and reconciling the GitHub checkpoint, report the active branch and revision, roadmap phase, next dependency-ready task, three progress measurements, and outstanding blockers and approvals. Then start implementation.

Prioritize closure of dependency-ready partial capabilities. For each, identify existing evidence, missing requirements, acceptance checks and blockers. Group related work into scoped actionable tasks. Record stable IDs, dependencies, outputs, acceptance, verification and completion conditions in the existing implementation plan and queue. Continue independent work when a capability depends on future work or unavailable evidence.

In PROGRESS.md report fully verified capabilities out of 88 from the registry, requirement implementation and verification separately, and actionable task completion. Use the actual number fully verified divided by 88. Keep parent workstreams outside task counts. Record active, remaining and blocked tasks separately, and state how many parent workstreams still need decomposition. Record identifiable implemented, verified, partial, remaining, blocked and live-pending requirements using stable registry IDs. Disclose gaps in decomposition. Record pending CI, platform, provider and manual evidence by type. Refresh evidence when relevant implementations, dependencies or acceptance criteria change. A passing test or completed slice is evidence only for the requirements it exercises.

4. Mandatory Sub-Agent Orchestration

Actively use sub-agents wherever supported and beneficial, following the sub-agent orchestration protocol in Appendix B of the master specification.

Delegate independent work such as:

* Feature and module implementation.
* Technical research.
* API and SDK compatibility investigation.
* Unit and integration test implementation.
* Regression verification.
* Architecture reviews.
* Security reviews.
* Documentation and requirements traceability.

The main agent must remain responsible for:

* Overall architecture.
* Task decomposition.
* Dependency management.
* Shared contracts.
* Sub-agent coordination.
* Integration.
* Final verification.
* Capability tracking.
* GitHub checkpoints.
* Cross-account handoff.

Give each sub-agent only the context necessary for its assigned task.

Do not send the entire master specification or entire repository context to every sub-agent.

Assign explicit file ownership and modification boundaries.

Prevent overlapping modifications, duplicated research, repeated analysis, and conflicting architectural decisions.

Prefer parallel execution for genuinely independent tasks.

Use smaller or lower-cost models for suitable tasks where supported, without compromising correctness.

Optimize total token consumption, not merely the main agent’s context window.

Avoid unnecessary nested sub-agents and excessive delegation overhead.

If sub-agents are unavailable, continue implementation using the main agent.

5. Token and Context Optimization

Use progressive context loading throughout implementation.

After the initial master specification review:

* Load only relevant specification sections for each task.
* Reuse persistent architecture decisions.
* Reuse existing research and verification evidence.
* Inspect only relevant source files and contracts.
* Use incremental project analysis.
* Avoid repeatedly scanning the entire repository.
* Avoid repeatedly reading the entire master specification.
* Avoid regenerating existing implementations.
* Avoid unnecessary repetition of previously verified work.
* Use targeted tests during implementation.
* Run broader regression suites at appropriate integration and release gates.
* Keep sub-agent reports concise, actionable, and evidence-based.

Persist important discoveries so future agents do not repeat the same research.

Never sacrifice implementation correctness, security, or required verification solely to reduce token consumption.

6. Implementation Requirements

Implement the complete Master Implementation Specification.

Do not stop after planning, scaffolding, or completing the MVP.

Preserve the agreed product principles:

* Architecture independence.
* AI-optional operation.
* Deterministic-first execution.
* Extensible architecture profiles.
* Custom skills, rules, templates, and generators.
* Core infrastructure discovery and reuse.
* Specification-driven feature generation.
* Hybrid AI integration.
* Deterministic fallbacks.
* Progressive feature enhancement.
* Design system independence.
* Liquid Glass support.
* Project intelligence.
* SDK migration and modernization.
* Comprehensive validation and verification.
* Safe maintenance and refactoring.
* Cross-platform CLI compatibility.
* Plugin and extension support.

Implement real functionality rather than placeholder modules or simulated success.

Do not introduce unnecessary complexity or hardcode a particular Flutter architecture into the universal CLI core.

Continue independent implementation whenever another capability is blocked.

7. Mandatory Incremental Checkpoint Loop

For every meaningful implementation unit:

1. Select the next dependency-ready task.
2. Record the active task.
3. Load the minimum necessary context.
4. Delegate independent work to suitable sub-agents.
5. Implement the functionality.
6. Integrate sub-agent contributions.
7. Format changed files.
8. Run relevant static analysis.
9. Run applicable tests and validators.
10. Review the actual Git diff.
11. Verify acceptance criteria.
12. Update the capability registry.
13. Update progress and verification evidence.
14. Update architecture decisions where applicable.
15. Update blockers and remaining requirements.
16. Update HANDOFF.md.
17. Update NEXT_TASKS.md.
18. Create a meaningful scoped Git commit.
19. Push or persist the checkpoint through the supported GitHub workflow.
20. Verify remote persistence.
21. Continue with the next actionable task.

Do not wait until the end of the entire implementation phase or session to push progress.

Make a bounded work-in-progress checkpoint during long tasks when interruption is possible. Identify unfinished requirements and verification in the handoff. Verify the previous checkpoint against the remote branch or pull request head before beginning the next meaningful task.

For long-running tasks, create smaller intermediate checkpoints.

Preserve incomplete implementation on the authorized implementation branch with an accurate work-in-progress status.

Do not mark incomplete or unverified capabilities as completed.

Remote persistence takes priority over starting additional implementation tasks.

The main agent is responsible for ensuring that completed sub-agent work is not left exclusively inside temporary workspaces.

8. Cross-Account Recovery

Assume the current session may terminate unexpectedly because of usage limits, context exhaustion, network failures, or account changes.

Every remotely persisted checkpoint must allow the next agent to determine:

* The complete product requirements.
* The current implementation phase.
* The last completed task.
* The active or interrupted task.
* Completed and verified capabilities.
* Partially implemented capabilities.
* Remaining requirements.
* Known failures and blockers.
* Approved architectural decisions.
* Relevant implementation files.
* Relevant tests.
* The exact next actionable task.

Maintain the continuation instructions defined in Appendix C.

Future agents must resume from the latest valid GitHub checkpoint rather than restarting the project.

Actual source code, Git history, and verification evidence must take precedence over stale progress summaries.

Do not assume unpushed work from another cloud session is recoverable.

9. Codex Cloud Environment

You are operating through Codex Cloud, initiated from the ChatGPT mobile application.

Do not assume access to my personal computer, local filesystem, private Flutter Base, private architecture skills, or existing private Flutter projects.

Use independently authored reference profiles and realistic example projects.

Install required Dart and Flutter tooling where supported.

Use GitHub Actions for supported cross-platform verification.

Record unavailable platform toolchains, external integrations, provider credentials, and live verification requirements honestly.

Distinguish actual implementation, automated verification, mocked integration verification, and live provider verification.

Never fabricate test results or claim unsupported functionality.

10. GitHub and Release Safety

* Preserve existing repository content and authorized user changes.
* Use meaningful, scoped commits.
* Keep the stable branch protected from incomplete implementation.
* Use an authorized implementation branch for incremental checkpoints.
* Never force-push.
* Never overwrite another agent’s work.
* Never commit credentials, secrets, or sensitive information.
* Never automatically commit unrelated user changes.
* Never change repository visibility without authorization.
* Never publish to pub.dev without explicit approval.
* Never claim remote persistence without verifying it.

11. Definition of Done

A capability is complete only when its applicable requirements are implemented, acceptance criteria are satisfied, required verification is performed, and supporting evidence is recorded.

Partial implementation must remain explicitly classified as partial.

External or environmental blockers must remain visible in the capability registry.

Do not remove difficult requirements from the agreed scope.

Continue until the complete agreed product scope is implemented and verified, subject to explicitly documented environmental limitations.

12. Final Execution Instruction

Do not merely produce an implementation plan or describe what you intend to build.

First, inspect the repository and immediately preserve any existing authorized local implementation work on GitHub.

Then establish or restore the persistent continuity infrastructure.

After that, proceed with actual implementation using cost-aware sub-agent orchestration.

Implement, test, verify, document, commit, push, verify remote persistence, and continue.

Never leave substantial implementation progress exclusively inside the local or temporary cloud workspace.

Follow every applicable requirement in the persisted master specification and its approved amendments.

Do not stop after completing a single task or implementation phase while additional independent work remains possible.

Begin execution now.
