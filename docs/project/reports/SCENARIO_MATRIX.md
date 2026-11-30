# End-to-end scenario evidence

This matrix follows §90. Each row identifies the observed coverage and the acceptance work still open.

| Scenario | Current evidence | Remaining acceptance |
| --- | --- | --- |
| A — No AI or architecture | Verified end to end locally on Linux at `4438f92`: path activation, offline init, make model/screen, contract import, default list and form, fast validation, Flutter analysis and four widget tests. Real Web build evidence is in T-001e. | Repeat installed CLI flow on macOS and Windows for broader distribution evidence. |
| B — Custom architecture without AI | Scoped CLI tests exercise a pinned local profile, custom generation and protected paths. Infrastructure tests resolve local public core roles. | Generate profile-compatible features that actually reuse the resolved roles, then verify their behavior and pending review. |
| C — Figma unavailable | No-design network-free fallback renders the generated Flutter fixture. Feature tests preserve explicit Figma references and pending enhancements. | Exercise discovery failure, default UI and pending final design in one integration scenario. |
| D — AI later available | Pending feature enhancements and scoped portable handoffs are stored and queried. | Attach a provider, apply a UI-only scoped change and prove API and business logic preservation. |
| E — Direct model API | Contract tests cover local CLI policies and no-AI failure modes. | Implement scoped provider capability and approval-aware execution. Test live calls with separately authorized credentials. |
| F — External handoff | Feature export filters design and credential-bearing links, applies a byte budget and records provenance. Optional ADR context is tested. | Apply a change in an external agent, re-index and validate the feature. |
| G — Custom generator | Tests generate from an inline manifest, verify destination and content, compare dry-run hashes, and reject protected writes. | Verify custom generation from an activated CLI and capture a reproducible cross-platform example. |
| H — Architecture independence | CLI and service tests run minimal and separate local profiles using shared core commands. | Implement and test three independently authored Flutter profile examples with comparable real workflows. |
| I — SDK upgrade | Local SDK cache and read-only upgrade planning tests record evidence and missing verification. | Perform a real pinned version-range upgrade in an isolated fixture, verify platform behavior and rehearse recovery. |
| J — Liquid Glass | Native and renderer evidence remains unverified. | Implement optional adaptive rendering, accessibility behavior and visual/performance checks on supported targets. |
| K — Dirty worktree | CI verifies Git inventory on Linux, macOS and Windows. Journal tests handle interruption and preserve later edits, missing files and competing receipts. | Verify authorized transaction recovery and preservation of staged, unstaged and untracked unrelated changes. |
| L — Core contract change | Snapshot tests resolve symbols, compare saved contracts and detect role changes. | Verify downstream impact, compatibility classification and invalidation of affected evidence. |

Reproduce the verified pieces using the commands and revisions in the [verification report](../VERIFICATION_REPORT.md). Use the [capability register](../CAPABILITY_REGISTRY.yaml) for prerequisites and remaining work.
