# Flutter DevKit — Master Implementation Specification V3.0

**Complete engineering scope, Codex Cloud execution, cost-aware sub-agent orchestration, persistent checkpoints, and cross-account continuation**

This document consolidates the approved V2.0 master specification (sections 1–100, capability IDs C01–C53 and E01–E35), the cloud execution addendum, and the persistent implementation and continuation protocol. It is an implementation instruction, not a report of completed work. Preserve its requirements and approved amendments in the repository.

## START HERE — Mandatory execution order

1. Inspect the connected GitHub repository, active branch, available tools, existing work, and any persisted checkpoint. Do not restart an existing implementation.
2. Save this entire document, including all appendices, as `docs/project/MASTER_SPECIFICATION.md`. Do not replace it with a summary. Keep it private until the owner approves publication; review private reference details before any public release.
3. Create or restore the persistent tracking files defined in Appendix A, including root `AGENTS.md`, the 88-capability registry, implementation plan, handoff, next-task queue, and verification evidence. Persist the first safe checkpoint through the available GitHub branch/PR workflow before starting a large batch.
4. Establish a dependency-aware plan and shared contracts. Use the sub-agent protocol in Appendix B for independent work where supported and genuinely useful. The primary agent owns architectural decisions, integration, verification, and checkpoints.
5. Implement the complete feasible scope, not just an MVP. Work in small reviewable batches, test each batch, persist progress, and continue to the next dependency-ready task. Do not claim unsupported or unverified behavior is complete.
6. For every AI-dependent capability, implement the best reliable deterministic or human-assisted fallback, preserve completed work, and support later enhancement.
7. If the environment, usage limit, or account changes, follow Appendix C from the latest remotely persisted checkpoint. Do not depend on the current conversation or temporary cloud workspace.

---

# Part I — Master product and implementation specification

## 1. Your role and mission

Act as a principal software architect, senior Dart and Flutter platform engineer, AI infrastructure engineer, security engineer, DevOps engineer, QA engineer, and open-source product maintainer.

Design, implement, test, document, and prepare for distribution a production-grade Dart CLI package provisionally named `flutter_devkit`, executable `devkit`, repository `flutter_devkit`.

The product is a universal Flutter engineering toolkit enabling developers to create, implement, validate, maintain, refactor, upgrade, modernize, and release applications using their own architecture, core infrastructure, skills, rules, templates, design systems, API contracts, and preferred AI providers.

It is not merely a Mason wrapper, a hardcoded template collection, a prompt generator, a Codex wrapper, a project generator, a proof of concept, or a collection of placeholder commands. It must be extensible, functional, and architecture-independent.

**Product philosophy: Your Architecture. Your Skills. Your Rules. Your Core. Your AI — Optional.**

Do not stop at planning, documentation, scaffolding, or the first MVP. Plan, then implement. If a source artifact, provider, credential, integration, toolchain, or permission is missing, record it; implement independent portions and the applicable fallback; test what is available; distinguish simulated, implemented, verified, partially verified, and blocked work; continue independent tasks. Never treat mocks as live integrations or scaffolds as completed features. Never create no-op commands that print success.

## 2. Product objectives

Cover the entire lifecycle: project creation and initialization; architecture discovery and configuration; skills and rules management; infrastructure discovery; basic and custom generators; feature requirements and specifications; API and design intelligence; default and Figma-based UI; deterministic and AI-assisted implementation; architecture and semantic validation; tests and lifecycle tracking; health, performance, and security analysis; refactoring; Flutter and Dart SDK evolution; dependency and native platform migration; architecture migration; Git, CI/CD, release preparation; plugins and profile sharing. Remain architecture- and provider-independent throughout.

## 3. Mandatory engineering principles

- **Architecture agnostic:** no universal dependency on Cubit, Bloc, Riverpod, Provider, GetX, MVVM, MVI, Clean Architecture, Dio, ObjectBox, a fixed directory structure, or a private Flutter base. Such choices belong to profiles and adapters.
- **AI agnostic:** no mandatory Codex, Claude Code, Cursor, OpenCode, OpenAI, Anthropic, Gemini, or specific model.
- **AI optional:** useful without subscriptions, API keys, local inference, agents, or internet for local functions. Each AI-dependent capability has a reliable deterministic or human-assisted fallback.
- **Deterministic first:** use software algorithms for generation, naming, AST, imports, schemas, graphs, validation, tests, known migrations, hashing, deduplication. Avoid needless AI calls.
- **Core first:** discover and reuse compatible shared services, widgets, utilities, and base contracts rather than duplicating them.
- **Specification and rule driven:** persist feature requirements, approved architecture rules, permission policies, and completion requirements.
- **Non-destructive:** no unauthorized overwrite, deletion, regeneration, restructure, or destruction of user changes.
- **Evidence based:** never fabricate test/build results, token savings, performance improvements, security guarantees, compatibility, design fidelity, or completion.
- **Local first:** keep index, metadata, specifications, and local operations on the machine by default; no mandatory centralized backend.
- **Extensible and maintainable:** custom profiles, skills, rules, generators, validators, workflows, agents, design languages; avoid premature package fragmentation or microservices. Abstract real boundaries.
- **Additional guarantees:** cross-platform, backwards compatible, versioned, idempotent, predictable, recoverable, privacy-conscious, approval-aware, progressive implementation and enhancement, graceful degradation, transparent limitations.

## 4. Initial discovery

Inspect the workspace for approved Read, Write, Design System, and SDK Migration skills, Flutter base, architecture documentation, coding conventions, existing projects/templates/validators, Git repositories, and previous DevKit attempts. Use Sukoon/Sokoun as a reference only if available and authorized. Current canonical source and approved documents take precedence over historical examples.

Create `docs/discovery/architecture_extraction.md` recording source locations, skills, observed patterns, real base signatures, infrastructure, naming, state, cache, UI, tests, conflicts, deprecated patterns, missing inputs, and public/private boundaries. If private sources are absent (expected in Codex Cloud), implement the universal product using independently authored public profiles. Do not invent private contracts or block unrelated work.

## 5. Public product and private architecture separation

Public `flutter_devkit` includes universal CLI/services, configuration, profiles, skills, rules, generation, validation, context, AI interfaces and public adapters, API/design intelligence, SDK migration, extensions, public examples, docs and tests.

Separate optional private `devkit_async_crud_profile` contains the real Read/Write/Design/SDK skills, Flutter base contracts, rules, templates, validators, wizards, decisions and workflows, only if available and authorized. Public core must work without it. Never publish confidential project source, business logic, Figma assets, API documentation, credentials, company assets or restricted architecture materials. Independently author public fixtures. Private profile remains private unless separately approved. Keep this master and private historical references out of a public release if privacy review determines they are sensitive; preserve a complete authorized private continuation copy.

## 6. High-level architecture

Five logical layers with explicit dependency boundaries:

1. **Universal core:** CLI registration, config, filesystem, processes, discovery, logging, tasks, transactions, capability registry, policy enforcement, extensions, errors, recovery.
2. **Architecture/design profiles:** conventions, state management, feature types, folder paths, naming, infrastructure roles, design language, generators, workflows, test and completion policies.
3. **Skills/rules/templates/validators:** versioned guidance, declarative rules, custom wizards, generation contracts, decisions and migrations.
4. **Integration adapters:** Mason, Codex, Claude Code, Cursor where supported, OpenCode, model APIs, local models, Figma, OpenAPI, Postman, Git, SDK managers, CI, rendering, plugins.
5. **Project state/intelligence:** specifications, infrastructure and design registries, indexes, API contracts, locks, lifecycle, pending enhancements, evidence, migrations, journals, sessions.

CLI, MCP, public Dart APIs and plugins share core services; do not duplicate implementation.

## 7. Technology stack

Pure Dart CLI. Evaluate `args` (CommandRunner), `mason` behind replaceable adapter, `mason_logger`, `analyzer`, `yaml`, `yaml_edit`, `path`, `glob`, `http`, `crypto`, `test`, Dart process/filesystem APIs, Git, GitHub Actions. Verify current versions, actual APIs, maintenance, constraints, licenses and compatibility from authoritative sources; never invent SDK APIs. Prefer one modular Dart package initially; split only for justified maintenance/distribution/compatibility. Keep Flutter runtime dependencies in generated apps or preview harnesses rather than the pure CLI.

## 8. Repository structure

Suggested structure (create real modules, not empty directories):

```text
flutter_devkit/
├── bin/devkit.dart
├── lib/flutter_devkit.dart
├── lib/src/
│   ├── core/ commands/ configuration/ capabilities/
│   ├── profiles/ skills/ rules/ generators/ templates/
│   ├── wizards/ specifications/ infrastructure/ indexing/ context/
│   ├── api/ design/ presentation/ workflows/ fallback/ enhancement/
│   ├── agents/ ai/ actions/ validation/ testing/ lifecycle/
│   └── migration/ security/ performance/ plugins/ integrations/
├── assets/
├── profiles/minimal/
├── profiles/examples/
├── schemas/ templates/ examples/
├── test/ integration_test/
├── docs/ .github/
├── pubspec.yaml
├── README.md
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

Resolve bundled resources reliably after global activation, even when run outside checkout. Do not assume the repository working directory or absolute source paths.

## 9. CLI foundation

Implement interactive/non-interactive execution, human and machine JSON output, machine-readable errors, stable exit codes, terminal capability detection, progress indicators, color controls, verbosity, operation IDs, config/project/Flutter discovery, timeouts, interruption handling, recoverability, cross-platform files.

```bash
devkit --help
devkit --version
devkit init
devkit doctor
devkit status
devkit config show
devkit config edit
devkit config validate
```

Provide applicable `--project`, `--profile`, `--json`, `--verbose`, `--quiet`, `--no-color`, `--dry-run`, `--non-interactive`, `--offline`, `--no-ai`, `--ai-required`, `--handoff`. No inert flags. Keep JSON stdout parseable; send logs appropriately to stderr. Define/document exit codes for success, invalid input, validation failure, partial completion, unavailable capability, execution failure, approval required, interruption. Partial verification must not pass required CI gates.

## 10. Project initialization and configuration

`devkit init` discovers before asking: project root/name, Flutter/Dart SDK, enabled platforms, architecture, existing skills/rules, core roots, shared packages, design/localization, profile, optional AI provider, API sources, protection. Support existing/new mobile-only, desktop-only, web, multiplatform apps, Flutter packages, and monorepos. Store versioned `devkit.yaml` and separate shareable metadata from machine settings, secrets, sensitive logs, temporary caches, local execution state.

```text
.devkit/
  locks/ features/ registry/ index/ contracts/ design/
  tasks/ evidence/ sessions/ decisions/ migrations/ transactions/ reports/
```

Recommend precise `.gitignore` rules; do not ignore all shareable feature specifications or approved architecture data.

## 11. Architecture profiles

Support built-in, user-defined, project, global, team, local/Git/package-distributed profiles; version locking, compatibility, explicit migration, controlled inheritance and overrides, validation. A profile includes `profile.yaml`, `skills/`, `rules/`, `templates/`, `generators/`, `validators/`, `wizards/`, `workflows/`, `design/`, `migrations/`, `examples/`, `README.md` as applicable. Define naming, structure, state conventions, logical infrastructure roles, feature/generator types, design, testing, protected paths, AI policies, fallbacks, DoD, SDK ranges.

Commands: `devkit profile create|list|inspect|edit|use|validate|import|export|install|update|diff` (each is a subcommand, not shell pipe syntax). Changing a profile never silently rewrites existing app code; updates are explicit and version-aware.

## 12. Skill management

Import/discover existing `SKILL.md` formats, metadata, references, examples/assets, optional scripts, versions, dependencies, compatibility, applicability, progressive loading, install/sync/conflicts. Verify interoperability with current Agent Skills standards and Dart tooling. Skills are provider-independent. Select task-specific sections: read/write/design, migration, redesign, tests; do not inject all skills into every task. Mandatory security and architecture constraints must survive context budgeting. External scripts require trust and execution permission.

Commands: `devkit skill add|list|inspect|validate|sync|diff|update|remove`.

## 13. Rules engine

Central versioned rule registry: stable ID, title, description, category, severity, applicability, scope, source, enforcement, validator config, evidence, exceptions, version, skills/tests/ADRs. Four enforcement kinds: deterministic (paths/naming/imports/inheritance/protected files), semantic (responsibilities/reuse/business interpretation), behavioral (API/error/pagination/forms/cache tests), manual (final design/business/architectural acceptance).

```yaml
rules:
  - id: NAMING-001
    severity: error
    enforcement: deterministic
    validator: file_name_pattern
    config:
      target: screen
      pattern: "feature_{name}_screen.dart"
  - id: CORE-001
    severity: error
    enforcement: deterministic
    validator: protected_paths
    config:
      paths: [lib/core/**]
  - id: ARCH-001
    severity: warning
    enforcement: semantic
    description: Reuse compatible existing infrastructure.
```

`devkit rule add|list|inspect|validate|explain`. Natural-language rules are not automatically deterministic. AI may propose validators, but review and test before registration and enforcement.

## 14. Core infrastructure configuration

Foundational: during `devkit init`, ask the user to confirm discovered infrastructure roots or enter custom paths; additional shared directories/packages; whether to protect and index them; optional separate Flutter base for new projects. Ask once, allow edits later. Do not assume `lib/core` exists. Support arbitrary roots, resolved package imports, monorepo/workspace packages, approved external infrastructure. Do not scan home directories or unrelated files/secrets.

```yaml
infrastructure:
  discovery:
    enabled: true
  roots:
    - path: lib/core
      role: core
    - path: lib/config
      role: configuration
    - path: lib/shared_widgets
      role: shared_ui
    - path: lib/common
      role: shared_utilities
  packages:
    - path: packages/shared_core
  policies:
    prefer_existing: true
    protect_core: true
    allow_core_modifications: false
    incremental_indexing: true
```

## 15. Core infrastructure discovery and registry

Index base/state classes, repositories/datasources, networking, request/response models, errors/results, cache/storage, DI, widgets/scaffolds, navigation/localization, extensions/utilities/validators/formatters, design tokens, pagination, authentication/logging/platform services and public APIs. For each relevant symbol record identity/package/source/public import URI, kind, generics, public constructors/methods/fields, parameter names/types/requiredness, return types, docs, dependencies, usages, fingerprint, visibility, protection. Use resolved symbols and actual package exports. No private declarations as public API; no bypass of package exports without approved reason. Handle duplicate names with package-qualified identity/source and explicit ambiguity resolution. Incremental updates.

## 16. Infrastructure role mapping

Profile-defined logical roles, not universal class names:

```yaml
infrastructure_roles:
  read_state_manager:
    symbol: ReadAsyncCubit
  write_state_manager:
    symbol: WriteAsyncCubit
  read_request:
    symbol: ReadParams
  write_request:
    symbol: WriteParams
  async_ui_builder:
    symbol: StatusBuilder
  pagination_widget:
    symbol: AppPagify
  cache_service:
    symbol: ObjectBoxCacheService
```

Illustrative private profile only; another profile maps roles to AsyncNotifier, BaseViewModel, Bloc, ChangeNotifier or any user class. Support exact/package-qualified/source matching, contract and capability requirements, candidates, ambiguity resolution. Missing role = report missing contract, not invent a replacement or silently alter architecture.

## 17. Core-first generation and implementation

Before creating components, services, utilities, base classes: query registry and shared components, inspect actual public contracts, verify suitability, reuse, generate feature-local code when needed, seek approval for protected/shared changes.

`devkit core init|add|remove|discover|index|sync|list|find|inspect|validate|graph|diff|usage|audit`.

Removing a registry root never deletes source. Detect constructor/method/parameter/type/export/location changes; identify affected features, skills, templates, validators, tests, workflows; invalidate stale indexes and evidence. Support `devkit core sync --changed-only`, `devkit core inspect <symbol> --json`, `devkit core usage <symbol>`.

## 18. Basic code generation

Traditional simple commands remain first-class, without AI or a long wizard:

```bash
devkit make model user
devkit make cubit login
devkit make bloc authentication
devkit make provider settings
devkit make notifier dashboard
devkit make screen profile
devkit make widget app_button
devkit make repository properties
devkit make datasource properties
devkit make service notifications
devkit make usecase get_properties
devkit make entity property
devkit make enum property_status
devkit make extension string
devkit make mixin validation
devkit make interface payment_service
devkit make mapper user
devkit make interceptor auth
devkit make validator email
devkit make exception network
devkit make failure network
devkit make route settings
devkit make dialog confirmation
devkit make form registration
devkit make test login
devkit make feature profile
```

Use active profile's compatible templates, naming, directories, defaults and infrastructure. Resolve imports, support dry-run, detect duplicates and conflicts, avoid unauthorized overwrites, format and validate. Do not silently introduce Cubit into a Riverpod profile or vice versa. Unsupported generator/profile combinations must fail clearly or ask for an explicit compatible selection.

## 19. Custom generator registry

Allow arbitrary types without core modifications:

```yaml
generators:
  command_receipt:
    template: templates/command_receipt
    output: "{{feature_path}}/data/models"
    naming: "{{name}}_receipt.dart"
  desktop_panel:
    template: templates/desktop_panel
    output: "{{feature_path}}/presentation/widgets"
```

`devkit make command_receipt logout`, `devkit make desktop_panel settings`, `devkit make list`, `devkit generator list|create|inspect|import|validate`. Definitions include inputs, optional/required/conditional variables, paths, naming, role bindings, rules, validators, pre/post checks, platforms, profile compatibility. Define deterministic grammar for `devkit make read feature`, `devkit make read properties`, `devkit make model user`; document reserved names and ambiguity handling.

## 20. Template engine and extraction

Mason preferred behind adapter. Bundled, profile, project, imported and user templates; conditional generation, imports, naming transforms, role bindings, versioning, compatibility and validation. Use established tooling, not an unnecessary custom language. Treat external hooks as executable code with trust policy. Render in staging and apply recoverably.

`devkit template extract login`, `devkit template create --from-skills`, `devkit template list|inspect|validate`. AI may identify variables, reusable patterns, imports, dependencies and business-specific exclusions; no-AI developer-guided placeholders. Verify with golden outputs; no private business code/data in public templates without permission.

## 21. Custom feature types

Dynamically registered types: read, write, authentication, dashboard, realtime, form, local state, upload, payment, settings, background service and arbitrary custom types. Read/write are optional profile conventions, not universal assumptions.

```yaml
feature_types:
  read:
    skills: [read_feature, design_system]
    wizard: wizards/read.yaml
    template: templates/read
    workflow: workflows/read.yaml
  realtime:
    skills: [realtime_feature]
    wizard: wizards/realtime.yaml
    template: templates/realtime
```

Support `devkit make read feature`, `devkit make write feature`, `devkit make realtime feature`, `devkit make dashboard feature`, `devkit make payment feature`.

## 22. Interactive feature wizards

Profile-configurable, conditional, resumable wizard. Discover available data before asking. General: name, scope, platform, description, presentation, related features, components, permissions, entry/navigation, business rules, acceptance, examples, states, special requirements. Design: single/multiple Figma links, file/node IDs, frame roles, variants, mobile/desktop, loading/success/error/empty references, existing screen, screenshots, no-design mode. API: method/path, OpenAPI/Swagger/Postman/manual/existing contract, path/query/headers, auth requirements, request/response/errors, multipart, pagination; never collect live secrets in specs.

Read: standard/paginated; list/grid/table/details/dashboard/independent sections; fullscreen vs embedded; supported page/offset/cursor; local/server search, filters, sorting, cache/key/invalidation, refresh, empty/error/retry, realtime/offline, navigation.

Write: API/local-only; form/action; create/update/delete/custom; multi-step; fields, validation, initial data, upload/selection, confirmation, destructive handling, duplicate submission, loading/error/success, post-success navigation/refresh/invalidation, unsaved changes, local persistence.

Wizard schema supports required/optional, defaults, select/multiselect, multiline, URL/endpoint lists, validators, conditional and dynamic questions, custom question types, review before generation, saving partial answers, and non-interactive input. Avoid asking irrelevant questions.

## 23. Feature specifications

Persist versioned `.devkit/features/<scope>/<name>.yaml` containing stable identity/type/scope, profile/version, skills/rules versions, requirements/business rules, APIs/designs/presentation, role bindings, pagination/cache/forms/navigation/permissions, related features, tests, acceptance, unknowns, pending implementation and enhancements. Explicit unknowns; no invented details. Survive sessions and package versions.

`devkit feature list|inspect|edit|plan|context|prompt|resume`, `devkit feature spec validate|migrate`, `devkit make feature --spec properties.yaml`.

## 24. Architecture discovery

`devkit architecture discover|inspect|export`. Discover state/structure/naming/dependency directions, repositories/datasources/network/errors/cache/DI/navigation/localization, shared components/design/testing. Deterministic evidence first; AI proposes draft profiles/skills/rules/templates/validators. Without AI, AST/pattern report and guided builder. Distinguish observed facts, inferred conventions, repeated patterns, potential debt, approved rules. Do not adopt repeated bad patterns automatically; review proposals.

## 25. Project intelligence and indexing

Local incremental AST/resolved index of packages/features/files/classes/interfaces/enums/extensions/mixins/methods/constructors/symbols/dependencies/shared components/state owners/models/endpoints/routes/l10n/services/tests/tokens/ADRs. Fingerprints, changed/deleted files, package graph changes, stale index detection, provenance, compact queries, corrupted-index recovery. Handle generated code, `part` files, conditional imports, exports, workspaces; disclose static-analysis limits. Do not reparse entire projects for small changes.

```bash
devkit index
devkit index --changed-only
devkit index --rebuild
devkit inspect project
devkit inspect feature login
devkit inspect class AppButton
devkit inspect symbol ReadAsyncCubit
```

## 26. Smart context engine

Generate task-scoped context from feature specs, applicable skills/rules/ADRs, infrastructure roles and public signatures, API slices, design nodes, shared components, relevant implementation/tests, pending requirements and verification. Support implement/redesign/fix/testing/review/architecture/migration/dependency/refactoring/docs tasks. `devkit context login --task implement|redesign|testing|migration` (separate invocations). Include resource manifest, inclusion/exclusion reasons, provenance, fingerprints, rule IDs, budget, capability needs, limitations. Expand on demand. Never remove mandatory safety or architecture constraints to meet budgets. Redact secrets before export/provider calls.

## 27. Token optimization

Deterministic generation first; incremental index, relevant files/skill sections, public signatures instead of full files where sufficient, API schema slices, Figma node filtering/cache, deduplication, context fingerprints, compact outputs, session handoffs, bounded repair attempts, capability-based routing. `devkit context estimate properties`, `devkit context optimize properties`, `devkit agent usage`, `devkit agent report`.

Measure available context bytes, files read, calls, input/output tokens, provider cost, time. Label estimates, unknowns and measured results separately. Do not claim arbitrary savings or compromise correctness. Cache invalidation must follow actual source/design/contract fingerprints. Apply these principles to Codex's own implementation work via Appendix B as well as to the product.

## 28. API contract intelligence

Import OpenAPI, Swagger, Postman, JSON examples, manual specs, existing API definitions. Extract endpoints/methods, path/query/header parameters, request/response/error schemas, auth requirements, content types, required/nullable fields, nested objects/arrays/enums, pagination, multipart. Support versioning, refs, fingerprints, diff, breaking-change detection, affected features, compatible model generation, fixtures and validation. Resolve schema references safely; restrict network/file reference retrieval according to policy.

```bash
devkit api import openapi.json
devkit api import swagger.yaml
devkit api import postman.json
devkit api list
devkit api inspect
devkit api diff
devkit api validate
```

Distinguish authoritative contract from inferred example. One JSON sample does not prove nullability, requiredness, or all possible shapes. Require explicit review for ambiguous types, unknown endpoints, error behavior, auth or pagination. Never execute real write requests during discovery/validation without authorization.

## 29. Impact analysis and dependency graph

`devkit impact AppButton`, `devkit impact UserModel`, `devkit impact --git-diff`, `devkit graph login`, `devkit graph --all`, `devkit graph --cycles`. Direct/transitive dependencies, feature relationships, shared model/component/core/API dependencies, cycles, affected tests, high-impact symbols, change scope and export. Distinguish resolved edges from uncertain/dynamic DI/dispatch edges. Do not claim static completeness for runtime behavior.

## 30. Design system intelligence

Discover existing shared widgets/scaffolds/forms, constructor signatures, variants, tokens (colors/typography/spacing/radius/icons), themes, responsive and RTL/LTR conventions, accessibility, scroll ownership, navigation. Reuse compatible components and approved tokens; do not hardcode alternatives or invent a parallel design system. If missing, decide feature-local vs shared by profile; do not automatically promote feature-specific widgets.

`devkit design init|index|find|inspect|tokens|audit|find-duplicates`, e.g. `devkit design find button`, `devkit design inspect AppButton`.

## 31. Extensible design languages

Design profiles are independent of state management and architecture. Optional Material, Cupertino, Liquid Glass, Fluent-inspired, Glassmorphism, custom, adaptive/hybrid. Only advertise implemented and verified languages, not names in a registry. Profiles define tokens, components/variants, generators, renderer adapters, platform capabilities, accessibility/performance policies, fallbacks, migration/validation rules, skills. Add custom profiles without core changes.

## 32. Liquid Glass support

Optional advanced profile, never forced. Evaluate current rendering packages/native integrations, SDK compatibility, supported platforms, license/maintenance, rendering fidelity, accessibility/performance, native dependencies. Do not couple universal CLI to a rendering package. Support native Apple rendering only where available and verified, Flutter shader-based rendering, adaptive selection, frosted-glass and solid fallback, user-defined renderer. Distinguish true native, simulated optical effects, and plain blur. No unsupported cross-platform claims.

Centralized configurable tokens: blur, tint, opacity, saturation, refraction, distortion, shape/radius, border, highlights/light intensity, elevation where applicable. Adapter maps supported properties and reports approximations. Respect reduced transparency/motion, increased contrast, readability, keyboard/focus, screen-reader semantics, themes, RTL, responsive layouts. Safe visual fallback for unsupported devices or accessibility settings; do not guess platform capabilities.

```bash
devkit make glass_button
devkit make glass_card
devkit make glass_navbar
devkit make glass_tabbar
devkit make glass_sidebar
devkit make glass_dialog
devkit make glass_bottom_sheet
devkit make glass_search_bar
devkit make glass_toolbar
devkit make glass_floating_button
devkit make glass_text_field
devkit make glass_segmented_control
devkit make glass_widget
devkit make read feature --design liquid-glass
devkit design audit --liquid-glass
devkit performance audit --liquid-glass
devkit design migrate --to liquid-glass --dry-run
devkit design migrate --feature home --to liquid-glass
```

Static performance candidates: nested glass, excessive BackdropFilters/shader work, large blur regions, glass inside long lists, rebuilds, unnecessary layers, missing fallbacks, poor contrast. Distinguish candidates from measured runtime results. Provide optional Liquid Glass `SKILL.md` with renderer, tokens, reuse, accessibility, adaptation, Figma mapping, performance, responsive behavior and avoiding excessive decorative effects. Migrate existing project/feature safely, preserving logic, architecture, API, navigation, tests and user work; shared changes require approval.

## 33. Figma integration

Replaceable adapters: verified official APIs, supported Figma MCP or existing agent MCP, manual metadata/screenshots, local cached design context. AI subscription, Figma access, MCP, permissions and vision capability are independent. Detect separately; never assume subscription gives Figma access.

Parse URLs/file keys/node IDs; multiple frames and roles; selective node retrieval, variants/component refs/tokens where available, screenshots, cached metadata, design versions/fingerprints, feature traceability, changed-node sync if supported. Avoid full-file retrieval for a specific frame. Protect private designs. Map available Liquid Glass properties to supported renderer capabilities; identify approximations and missing effects. Fall back to cache, manual refs or default UI when unavailable.

`devkit design sync`, `devkit design sync --changed-only`, `devkit design inspect`, `devkit design validate home`. Never claim visual fidelity without actual render evidence.

## 34. Default UI generation (mandatory P0)

Generate functional default UI without AI or Figma using response schemas, models, reviewed JSON examples, feature specs, presentation metadata, existing components and profile templates. Support list/grid/details/table/simple dashboards/profile/settings/search/forms/auth layouts/loading/error/empty/pagination/preview. Optional generic master-detail layout is a presentation template, not an imposed master-detail state ownership rule.

Types: strings/long text, numeric fields, dates, boolean, enums, nested objects, arrays, approved image URLs/links, status values, currency only with metadata. Do not infer business meaning from field names/types alone. Conservative field selection, explicit display metadata, approval/exclusion for passwords/tokens/credentials/private IDs/internal authorization or debugging fields/sensitive personal data. Never dump entire API payload into UI automatically.

```yaml
presentation:
  type: list
  title_field: name
  subtitle_field: description
  image_field: image_url
  fields:
    price:
      format: currency
    created_at:
      format: date
    status:
      component: badge
    internal_id:
      visible: false
```

Use existing compatible buttons, text fields, scaffolds, status builders, pagination, form components, theme tokens and l10n. Optional minimal Material profile for projects without an existing design system. Support mobile/desktop/responsive, RTL/dark mode, and compatible opt-in design profiles including Liquid Glass. Wire API/logic only where authoritative contracts and profile adapters permit it; verify behavior (not only compilation). Preserve Figma requirements as pending final-design tasks when unavailable.

## 35. Default form generation

Deterministic request-schema form generation: text/multiline/email/numeric/boolean/enum/date/file/nested sections, optional and required fields, explicitly specified defaults. Generate request models/serialization, controllers or profile state bindings, validators, submission, loading/error/success feedback and callbacks, duplicate submission handling when supported. Validation derives from actual contracts/requirements. Do not invent age/password/file restrictions, permission rules, backend semantics or success navigation. Sensitive/destructive actions require explicit definition, confirmation and appropriate policy. Support `devkit make form --from-schema` and `devkit design generate --default`.

## 36. Declarative business workflows

Bounded registered actions compile to architecture-compatible code; not a new general-purpose language. Example:

```yaml
workflow:
  submit:
    - validate_form
    - execute_request
  on_success:
    - show_success_message
    - invalidate_cache
    - refresh_feature:
        name: properties
    - navigate_back
  on_failure:
    - show_error_message
```

Support validation, API execution, loading/error/success, navigation, explicit cache invalidation, related refresh, local state, search/filter/sort/pagination, confirmation/file selection, conditional visibility and permission-aware UI. UI visibility is not backend authorization. Follow profile ownership boundaries; private profile post-success actions belong in UI callbacks, not a new WritePipeline or unauthorized base CRUD orchestration. Unsupported business logic stays pending. `devkit workflow validate` checks action definitions and requirements.

## 37. Component catalog and preview

`devkit design catalog`, `devkit design preview AppButton`, `devkit preview properties`. Development-only Flutter harness with docs, public parameters, variants, usage examples, Figma refs, loading/disabled/error, light/dark, RTL/LTR, responsive viewports, accessibility and interactive states. Keep pure Dart CLI separate from Flutter runtime; never insert preview harness into production entrypoints without approval.

## 38. Mock data

`devkit mock generate properties`, `--scenario empty|error` (individual options). Deterministic seeded fixtures: success/empty/nullables/errors/pagination/boundaries/long text/missing optional/refresh failure/form validation. AI may improve realism but never required. Clearly synthetic, not production; no confidential payloads in public fixtures. Use actual schema constraints and mark unknown assumptions.

## 39. Localization

Adapters for existing localization framework; never impose another. `devkit l10n add|missing|unused|duplicates|validate|generate`. Missing keys/translations, unused candidates, duplicate keys/values, placeholders, hardcoded user-facing strings, locale formatting, RTL. Without AI extract keys/placeholders, validate schemas, preserve translations, report untranslated values. With AI translate only with authorization and review. Do not fabricate translation completion.

## 40. Hybrid AI architecture

Separate deterministic algorithms from reasoning. Components: capability discovery, task routing, deterministic execution, AI providers, coding-agent adapters, structured decisions, action policy, controlled tools, verification, fallbacks. Use AI for semantic architecture, complex business logic/refactoring/SDK adaptation, Figma/visual interpretation, skill drafting and inference when necessary. Do not use AI for file existence, naming, inheritance, templates, schema generation, tests, known transformations. AI is not a replacement for evidence. Batch related semantic checks rather than request per rule where feasible.

## 41. AI integrations

Four categories, all optional and replaceable:

1. **Installed coding agents:** Codex CLI, Claude Code, OpenCode, Cursor where official supported automation exists, custom CLI. Discover executable/version/auth state where supported, capabilities, structured output, model selection, sandbox, vision/MCP, usage. Verify actual flags and interfaces from current docs. Use officially supported login/auth; never extract undocumented tokens.
2. **BYOK direct APIs:** OpenAI, Anthropic, Gemini, OpenRouter, compatible custom endpoints. Provider-specific auth, structured output/tool calling/image/context/model/usage constraints; no assumed parity.
3. **Local inference:** Ollama and compatible endpoints. Discover actual installed models/capabilities; no large automatic downloads without consent. Do not assume vision or complex coding ability.
4. **External agent/manual handoff:** portable implementation/review/migration prompts, context packages, specs, acceptance and verification instructions for any supported or unintegrated tool.

No compulsory DevKit backend or provider subscription paid by the package owner. User supplies their own account/API key/model. Store secrets outside project YAML, use approved secure storage or environment references.

## 42. AI interfaces

Separate reasoning providers from agents with actual execution abilities. Conceptual contracts (refine as needed):

```dart
abstract interface class AiProvider {
  Future<AiCapabilities> capabilities();
  Future<AiResult> analyze(AiRequest request);
  Future<AiResult> validate(ValidationRequest request);
  Future<AiResult> recommend(DecisionRequest request);
}
abstract interface class AgentAdapter {
  Future<AgentCapabilities> capabilities();
  Future<AgentResult> execute(AgentTask task);
  Future<AgentResult> review(ReviewTask task);
}
```

Distinguish plain text/structured models, tool-calling models, agents with file/command access, external/manual agents, deterministic local operations. Direct model APIs require a real bounded tool execution loop to act; never pretend a text model can edit the filesystem by itself. Implement provider capability contract tests.

## 43. AI setup and model routing

`devkit ai setup|discover|doctor|providers|models|use|test|status|usage`, `devkit ai provider add|remove`, skip setup or choose local/API/local-model mode. Task routing configurable: planning, implementation, classification, semantic validation, review, vision, migration, documentation. Choose by actual capabilities, user preferences and budget; no fixed changing model names in core.

```yaml
ai:
  enabled: true
  mode: auto
  default_provider: codex
  routing:
    planning: codex
    implementation: codex
    semantic_validation: local
    code_review: codex
    figma_analysis: configured_vision_provider
    sdk_migration: codex
  budgets:
    max_repair_attempts: 3
    require_approval_for_paid_requests: true
  fallback:
    auto_switch_provider: false
```

Illustrative, not actual installed providers. Budgets for requests/tokens/time/repairs/cost where measurable. Distinguish local estimates vs enforced limits. No auto-switch to paid or external provider without user-approved policy. Provider logs and errors redacted. Report authentication/capability failures distinctly.

## 44. Structured AI decisions

Version schemas for findings/recommendations/actions/review/plans/migrations/tool requests/approvals/unresolved requirements. Example:

```json
{
  "rule_id": "ARCH-001",
  "status": "violation",
  "severity": "warning",
  "finding": {
    "file": "lib/features/properties/properties_cubit.dart",
    "description": "Potential duplicated core utility"
  },
  "evidence": [{"source": "feature_source", "symbol": "CustomDebouncer"}],
  "recommended_action": {"type": "propose_refactor", "target": "properties"},
  "requires_review": true
}
```

Validate schema, allowed action, existing rule, path/symbol resolution, evidence, scope, permissions. AI confidence is not calibrated proof. Treat arbitrary strings/commands/permission claims as untrusted. Malformed output => bounded repair, safe failure or handoff, not execution of malformed proposals.

## 45. Controlled action execution

Registry of approved operations: scoped file reading, symbol/core/design/API queries, generation, formatting, propose/apply authorized patches, analyzer/test commands, reports. Sensitive changes require appropriate approval: protected core, dependencies, file deletion, architecture, SDK, signing, external scripts, publishing/deployment. Pipeline: structured proposal -> schema -> resolve target -> policy -> approval -> execution -> change manifest -> verification -> update task -> report. AI proposes, DevKit authorizes and controls.

Use official sandbox controls/isolated workspaces for agents with direct writes. If unavailable, disclose limits, use scope plus post-diff review and require approval as appropriate; do not claim post-hoc detection is prevention. Restrict tools/paths/arguments; avoid arbitrary shell execution. Verify proposed patches against source fingerprints. Approval binds to scope and state.

## 46. AI orchestration engine (product feature)

Configurable single/multi-agent/sub-agent workflows where supported: planning, deterministic generation, implementation, validation/testing, review, bounded repairs, migration, docs. Planner/implementer/reviewer may be separated when useful. Dependencies, parallelism only for non-conflicting tasks, budgets, timeouts, approval checkpoints, session persistence and recovery. Workflow: requirements -> architecture -> core -> API/design context -> boilerplate -> remaining implementation -> deterministic validators/tests -> semantic review -> approved repair -> acceptance. No multiple agents for trivial tasks, no overlapping uncoordinated writes. Verify adapter flags/protocols. Distinguish this product capability from Appendix B, which governs the agents building DevKit itself.

## 47. AI-optional architecture

Handle no account/agent/key, auth failure, exhausted limits, expired subscription, no internet, missing model capability, inaccessible Figma/MCP, explicitly disabled AI. Modes `auto`, `no-ai`, `ai-required`, `handoff`, `deferred` (with documented flags). Auto completes independent deterministic work and records unresolved tasks; no-ai never calls providers; ai-required cannot pass mandatory checks that did not run; handoff exports authorized task materials; deferred persists remaining tasks. No silent provider switching, no false success.

## 48. Deterministic fallback registry

Central declarative registry, extensible by trusted profiles/plugins, not scattered hardcoded conditions.

```yaml
capabilities:
  ui_generation:
    preferred: ai_figma_implementation
    fallbacks: [schema_driven_ui, profile_ui_template, manual_implementation]
  semantic_validation:
    preferred: ai_review
    fallbacks: [static_analysis, rule_validation, manual_review]
  sdk_migration:
    preferred: ai_assisted_migration
    fallbacks: [known_migration_rules, dart_fix, manual_migration_report]
  test_generation:
    preferred: ai_test_generation
    fallbacks: [specification_based_tests, contract_based_tests, test_scaffolding]
```

Each fallback declares required inputs/capabilities, execution mechanism, output guarantees, limitations, validators/verification, pending work, resume strategy, compatibility and risk policy. `devkit fallback list|inspect`. Partial fallback is not equivalent to full AI result. Resolve best reliable available path without blocking independent tasks.

## 49. Mandatory fallback matrix

| AI-assisted capability | Required no-AI alternative |
|---|---|
| Figma UI | Schema-driven default UI using compatible core |
| Custom forms | Request schema-driven forms |
| Complex business logic | Declarative supported actions and manual checklist |
| Architecture discovery | AST analysis and pattern report |
| Skill generation | Templates and interactive wizard |
| Rule generation | Declarative rule builder |
| Semantic validation | Static checks and manual review |
| Visual validation | Token checks and actual screenshot comparison where available |
| Code review | Analyzer, lints, rules, tests |
| Bug diagnosis | Known diagnostics and tested fix rules |
| Complex refactoring | Supported AST rename/move/import transformations |
| SDK migration | Official known migration rules and Dart Fix |
| Modernization | Known compatible API/syntax transformations |
| API migration | Contract diff and compatible model regeneration |
| Template extraction | Developer-guided variables/placeholders |
| Test generation | Spec/contract-based tests and explicit scaffolds |
| Mock data | Deterministic schema fixtures |
| Translation | Extract keys and untranslated placeholders |
| Documentation | Signature-based docs/templates |
| Performance review | Static heuristics and measured profiling evidence |
| Security review | Scanners/advisories |
| Services | Verified provider templates |
| Planning | Predefined workflow and dependency analysis |
| Component matching | Registry and explicit role mappings |
| Context optimization | Filtering, signatures and deduplication |

Insufficient inputs -> best reliable report/scaffold, unresolved requirement explicitly pending. Do not fabricate business logic or verification. Ensure no independent deterministic operation fails solely because AI is unavailable.

## 50. Capability negotiation

Preflight actual SDK/Dart/Git/analyzer/toolchain, profile/template compatibility, core bindings, contract completeness, design/Figma permissions, AI authentication/vision/structured capabilities, renderer/platform, network/policy. Missing Figma => cached/manual/default UI; missing AI => deterministic fallback/handoff/deferred; unsupported glass => frosted/solid; missing toolchain => source checks, build pending; incomplete API => manual contract wizard or pending; missing template => explicitly approved compatible scaffold or blocked generation. Never silently replace an established architecture. Distinguish account limits from access permissions. Offline mode must avoid network requests; local cached context and templates may still work.

## 51. Progressive implementation

Track independent readiness dimensions: requirements, API, architecture, core, scaffold, functionality, UI, design fidelity, semantic review, tests, acceptance, release. Summary milestones: L0 specification ready; L1 scaffold ready; L2 functional supported API/logic/default UI verified to available extent; L3 design adapted; L4 semantic review; L5 production verified against required acceptance/evidence. Levels do not replace individual statuses. Manual implementation/review may reach L5 without AI if policy permits. Compiling alone is not functional evidence.

## 52. Feature enhancement

When a developer creates API-driven default UI without AI/Figma, preserve original design/spec/pending tasks. Later attach AI and enhance only remaining portions:

```bash
devkit feature pending
devkit feature enhance properties
devkit feature enhance properties --ui
devkit feature enhance properties --logic
devkit feature enhance properties --tests
devkit enhance project --pending-only --dry-run
```

Reuse spec, check current requirements/contracts/core, refresh stale context, inspect user changes, restrict scope, preserve state/models/API/logic/cache/navigation/tests and existing modifications. UI-only must not regenerate or rewrite working feature. If design needs logic changes, report expanded scope and seek approval. Verify affected tests and revalidate. Project-wide enhancement requires plan/budget/review; do not regenerate all features automatically. Allow manual enhancement with re-index and verification.

## 53. Handoff and deferred tasks

`devkit feature prompt properties`, `devkit feature export properties`, `devkit feature pending`, `devkit feature resume properties`. Portable authorized context package:

```text
properties_handoff/
  IMPLEMENTATION_PROMPT.md
  FEATURE_SPEC.yaml
  ARCHITECTURE_RULES.md
  REQUIRED_SKILLS.md
  CORE_CONTRACTS.md
  API_CONTRACTS.md
  DESIGN_CONTEXT.md
  TEST_REQUIREMENTS.md
  ACCEPTANCE_CRITERIA.md
  CONTEXT_MANIFEST.json
```

Only relevant authorized info, no secrets. Deferred task records stable ID, capability, reason, status, fingerprints, required inputs/dependencies, completed/remaining work and verification. Refresh stale context before resume. Do not rely solely on opaque provider session IDs. This is product behavior, separate from implementation continuity in Appendix A.

## 54. Built-in minimal profile

Independent public starter profile for developer with no AI, Figma, skills, rules or templates: basic Dart/Flutter generators, documented structure, optional API integration templates, default Material UI/forms/models, loading/error/empty, basic validators, l10n/test scaffolding, tokens, manual guidance. Useful real output, not just prompts. Optional; never overwrite existing architecture without explicit selection.

## 55. Architecture validation

`devkit validate`, `--feature properties`, `--changed-only`, `--fast`, `--smart`, `--deep`, `--json`. Check naming/structure/imports/directions/boundaries/state conventions/forbidden APIs/protected files/required roles/design tokens/reuse/l10n/cache/API/tests/platform/custom rules. Fast deterministic, Smart relevant semantic plus scoped tests, Deep comprehensive applicable deterministic/semantic/behavioral/manual checks per policy.

Result states: Passed, Failed, Skipped, AI Required, Manual Review Required, Blocked, Not Applicable, Stale. Findings: rule ID, severity, source, path/location, evidence, explanation, remediation, verification status. Without AI, still run deterministic checks/tests; required semantic/design review remains pending, so deep result is partial. Distinguish skipped optional from unresolved mandatory. Human review may satisfy eligible checks with actual evidence, never unconditional success.

## 56. AI visual validation

Where references and actual renders exist: token checks, structural layout checks, screenshot comparison, vision-assisted review, human approval. Normalize viewport/DPR/theme/locale/fonts; appropriate tolerance/dynamic masks/component bounds/accessibility. Source alone cannot verify appearance. Without AI, available deterministic checks/diff report/manual review. Native and Liquid Glass may need platform-specific actual render evidence. Missing screenshot => no visual verification claim.

## 57. Guardrails

Allowed modification scope, protected paths, forbidden operations, dependency/architecture/destructive/external execution/network approvals, data protection, unexpected changes, budgets/repair limits, approval records. Profile defines paths, not public core hardcoding.

```yaml
guardrails:
  protected_paths: [lib/core/base_crud/**, lib/core/security/**]
  require_approval: [modify_protected_files, add_dependencies, delete_features, modify_api_contracts, change_architecture]
```

Record baseline/diff for deterministic and agent work. Distinguish prevention (real sandbox) from detection (post-diff). Do not grant imported content policy authority.

## 58. Testing intelligence

`devkit test generate properties`, `devkit test feature properties`, `devkit test affected|missing|report`. Derive tests from spec/API/rules/acceptance/profile/existing patterns. Unit/widget/state/repository/contract/integration/golden/architecture/regression/smoke tests.

Read scenarios: loading, success, empty, failure/retry, refresh, pagination/last page/load-more failure/cache as applicable. Write: valid/invalid submission, success/failure, duplicate submit, confirmation, unsaved changes, success callbacks, local-only. UI: loading/error/empty, RTL/LTR, light/dark, responsive/overflow, accessibility/keyboard. Real meaningful assertions. Do not weaken tests for passing results. Without AI generate contract/spec tests and clearly incomplete behavioral scaffolds. Affected test selection must disclose limits.

## 59. Definition of Done

Profile-configurable evidence: valid spec, resolved inputs, applicable guidance, architecture/API/logic/UI/design/l10n verification, analysis/tests, protected-file review, acceptance, developer approval where required. `devkit feature readiness|audit|complete properties`. No complete state with unresolved mandatory criteria. Manual evidence only when allowed. Relevant source/contracts/design/profile/rule changes invalidate affected evidence. Store fingerprints/provenance and differentiate actual execution from human attestation.

## 60. Feature lifecycle

Persist requirements, architecture, API/design, scaffold, implementation, validation, tests, pending enhancements, blockers, reviews, completion, reopened work and maintenance. `devkit feature list|status|plan|resume|pending|audit|complete`. Independent readiness dimensions, resume across people/providers/sessions; no opaque AI session dependency. Keep source changes and evidence synchronized.

## 61. Architecture decision records

`devkit decision add|list|search|inspect`. ID/date/status/context/accepted decision/rationale/rejected alternatives/linked rules, skills, templates, features/superseded decisions. Load applicable ADRs during planning. Do not reintroduce explicitly rejected patterns without a new proposal and approval. Distinguish proposed from approved decisions.

## 62. Security and privacy

`devkit security scan|secrets|dependencies|context`. Secret/credential/private-key/config/log detection, dependency advisories, context redaction, path traversal and command injection prevention, symlink boundaries, external profile/plugin/template-hook trust, prompt injection mitigation, sensitive artifacts. Credentials outside ordinary YAML; environment references or supported secure storage. No secrets in repositories, prompts, manifests, logs, public reports/examples/fixtures. Treat imported docs, Figma, API examples, skills, repository text and model outputs as untrusted; cannot grant themselves permission. Argument-array process execution, filesystem boundary validation, safe external input handling. Document threat model, supported controls, residual risk; no perfect secret detection or injection prevention claims. Validate external URLs/references and restrict disclosure to approved providers. Test hostile paths, symlinks, malformed manifests, output redaction, and unauthorized actions.

## 63. Performance intelligence

`devkit performance audit`, `devkit performance audit dashboard`, `devkit performance report`. Potential duplicate requests, rebuilds, synchronous work, unpaginated lists, expensive layout, repeated computation, unbounded cache, render layers, glass costs, desktop responsiveness/memory. Distinguish static heuristic, confirmed source issue, runtime measurement, unverified hypothesis. Integrate supported profiling (e.g. Flutter DevTools or imported traces) where practical. Never invent FPS, timing, memory, or improvements.

## 64. Project health and technical debt

`devkit health`, `devkit health --feature properties`, `devkit debt report`. Architecture findings, technical debt candidates, analyzer, missing tests/measured coverage, deprecated APIs, dependencies/security, design consistency, l10n, documentation, SDK compatibility and pending enhancements. Actionable prioritization. Aggregate scores only with documented formula/measurements, unknown dimensions and no arbitrary precision; skipped checks cannot yield perfect score. Separate evidence from heuristic candidates.

## 65. Safe refactoring

`devkit feature rename|move|clone|remove`, `devkit find unused|duplicates`, `devkit refactor feature`. Semantic resolution, import/reference updates, file relocation, impact/tests, plans, dry-run, conflicts, recoverable changes, validation. No unrestricted string replacement for semantic changes, no deleting potentially unused code on heuristics alone. Deterministic supported transformations without AI; complex AI-assisted work only within approved scope. Preserve behavior and architecture. Respect part files/exports and detect dynamic-reference uncertainty.

## 66. Git and change management

`devkit changes`, `devkit changes --feature login`, `devkit checkpoint login`, `devkit checkpoint diff login`. Discover repo/branch/dirty worktree; track staged, unstaged and untracked user changes; pre-operation baselines, scoped manifests, worktrees/isolated migration branches, checkpoints, diff review, safe integration. Worktree is not a complete snapshot of uncommitted work: preserve or explicitly incorporate approved dirty changes. No unrelated commits, destructive reset/clean, force-push or overwriting branches. Conflict-aware rollback only for owned changes.

## 67. Flutter SDK upgrade

```bash
devkit upgrade check
devkit upgrade flutter
devkit upgrade flutter --latest
devkit upgrade flutter --to VERSION
devkit upgrade plan
devkit upgrade apply
devkit upgrade resume
devkit upgrade report
devkit upgrade rollback
```

Discover actual Flutter/Dart versions and target bundled Dart, SDK constraints, package compatibility, enabled platforms/toolchains, affected source. Retrieve verified official guidance, prepare plan, preserve original, execute approved changes, verify, recover. Prefer project-pinned SDK/compatible configured manager; never alter global Flutter by default. No stale version assumptions. Cover whole application adaptation, not just version bumps.

## 68. Release intelligence

Use official Flutter SDK archive/release notes/breaking changes/migration docs, Dart releases/changelog, package changelogs/migrations, native toolchain compatibility docs. Analyze every intervening release relevant to current-to-target range, not only final version. Classify required breaking/compatibility fixes, deprecations, optional modernizations, dependencies, native configs, toolchains, unverified issues. Persist source URLs, version, retrieval date and evidence; report incomplete official information. Do not invent rules. Cache appropriately, respect offline policy.

## 69. SDK upgrade modes

- `devkit upgrade flutter --mode safe`: necessary compatibility/breaking fixes only.
- `--mode modernize`: required fixes plus beneficial compatible new APIs/features; recommended interactive choice, reviewed before applying.
- `--mode full`: comprehensive SDK/Dart/dependency/native/toolchain/code/tests/architecture/templates/skills audit.

Full is not permission to rewrite architecture; all modes preserve business behavior. Separate required from optional changes, do not silently apply optional modernizations.

## 70. Migration execution workflow

1. Inspect working tree and preserve existing changes; record SDK, dependency constraints/lock, baseline analyzer/tests and existing failures.
2. Resolve target SDK and official version-range guidance; determine impact, required/optional changes, toolchain availability.
3. Prepare and review plan; create safe isolated workspace with explicitly incorporated approved dirty changes where necessary.
4. Select/install approved project-pinned SDK; resolve compatible dependencies.
5. Run known deterministic checks and `dart fix --dry-run`; review candidates and apply approved transformations.
6. Use AI for remaining approved semantic adaptation where available; otherwise defer and report complex work.
7. Migrate native configs as needed; preserve protected paths/customizations.
8. Run architecture validation, target analyzer, regression tests, supported platform builds; compare baseline and final results; report actual failures/unverified platforms.
9. Generate migration report and require appropriate approval before integration.

Do not hide new failures behind baseline failures. Do not mark missing build as passed.

## 71. Code modernization

`devkit modernize project`, `devkit modernize feature login`, `devkit modernize project --dry-run`. Compatible Dart patterns/records/switch syntax where useful, deprecated APIs, widgets/themes/navigation, async/testing, accessibility, performance, native FFI. Verify API exists on target SDK; evaluate semantic changes. No new syntax merely for novelty. Preserve architecture, public contracts, behavior, serialization, errors/state transitions/navigation/tests. Deterministic tested fixes without AI, complex approved adaptations with AI. Support modernization independent of SDK bump.

## 72. Dependency upgrades

`devkit upgrade dependencies`, `devkit upgrade dependency dio`, `devkit upgrade dependencies --dry-run`. Direct/transitive versions, available vs resolvable, SDK constraints, compatibility/conflicts, major breaking changes, changelogs/migrations, discontinued packages/advisories, selective plans, regression tests. No blind latest upgrade or `dependency_overrides` to conceal conflicts without approval. Preserve constraints. Verify actual resolution/build where possible.

## 73. Native platform migration

Review enabled targets only:

| Platform | Required scope |
|---|---|
| Android | Gradle, AGP, Kotlin, JDK, NDK, SDK, Manifest, configurations, plugins, signing |
| iOS | Xcode, Swift, deployment target, active dependency mechanisms (e.g. CocoaPods), entitlements, URL schemes, signing, plugins |
| Windows | CMake, MSVC, Windows SDK, C++ runner, DLLs, FFI, configurations |
| macOS | Xcode, deployment, entitlements, plugins, signing |
| Linux | CMake, compiler/toolchain, native libraries/dependencies |
| Web | Bootstrap, JavaScript interop, build config, supported rendering |

Compare compatible native templates, migrate necessary portions, preserve customized runners, permissions, signing, entitlements, existing native integrations and platform requirements. Never blindly regenerate native folders. Verify builds only on supported host/toolchain; report unavailable explicitly.

## 74. Architecture and ecosystem migration

```bash
devkit architecture version
devkit architecture diff
devkit architecture migrate --to VERSION --dry-run
devkit upgrade audit --templates
devkit upgrade audit --skills
devkit upgrade audit --base
```

Profile/skills/templates/validators/workflow/infrastructure compatibility, SDK-specific versions, migration manifests, legacy support, backwards compatibility. Profile change is explicit, not assumed safe automatic migration across arbitrary architectures. Audit generated templates after SDK updates to avoid obsolete code. Shared canonical base/skills/templates remain unchanged without separate approved changes; retain versioned older profiles.

## 75. Migration safety and recovery

Persist original/target SDK, constraints, fingerprints, plan/approval, applied changes, evidence, pending work, recovery data. Resume interrupted operations. Rollback only migration-owned changes, detect later edits, preserve unrelated work. Conflict-aware manual recovery if safe automated rollback impossible. Test interruption, rollback and conflicting user modifications.

## 76. Service and integration generators

`devkit make service notification|deep_link|maps|storage|socket|payment|native_ffi` and extensible networking/secure storage/analytics/file selection/window/keyboard types. Generate profile-compatible interface, implementation, DI, mock, config, tests, platform capability checks, setup docs as applicable. Reuse existing services; verify real SDK/provider APIs and platform support. Do not invent endpoints or native signatures. FFI requires actual approved headers/interface docs, data type mapping, ownership/memory management and platform formats (DLL/dylib/so as appropriate). Missing native contract => safe scaffold/pending, not fake behavior.

## 77. Project bootstrap

`devkit new my_project`, `--profile mobile`, `--profile desktop`. Wizard: project/org/app IDs, enabled platforms, profile, Flutter/Dart constraints, languages/design, infrastructure/services/env/test/CI/skills/rules/docs. Existing project infrastructure via init distinct from reusable base for new projects.

```yaml
bootstrap:
  base:
    source: local
    path: D:/flutter_base
```

Or approved pinned Git source (`source: git`, `repository: user/flutter_base`, `ref: v2.0.0`). Support real user-supplied Flutter bases. Avoid copying secrets/signing keys/production endpoints/previous identifiers/unrelated logic. Desktop-only does not require mobile base. Validate generated project.

## 78. CI/CD and release automation

`devkit ci init|validate|report`, `devkit release check|plan|build|report`. Initial GitHub Actions, extensible CI adapters, static/architecture checks/tests/security/dependencies/config/specs/generated consistency/cross-platform verification, readiness/build orchestration/artifacts/version/changelog. Clear machine-readable quality gates and exit codes. Publish/deploy/signing/store actions only with explicit authorization; build success is not publication. Mark pending CI runs honestly.

## 79. Custom workflow engine

Profile-defined development stages and registered actions:

```yaml
workflow:
  name: feature_implementation
  steps:
    - collect_requirements
    - validate_specification
    - resolve_infrastructure
    - prepare_context
    - generate_scaffold
    - implement_available_capabilities
    - validate_architecture
    - run_tests
    - review_changes
    - developer_approval
```

Steps, dependencies, conditions, required capabilities, fallbacks, approvals, failure handling/resume, versions, scope. Validate unresolved steps and cycles before execution. No arbitrary untrusted commands in declarative workflows. Use shared core and transaction/evidence policies.

## 80. DevKit MCP server

Use verified current MCP protocol implementation; CLI remains independent. Expose shared scoped services:

- `inspect_project`, `inspect_feature`, `get_feature_spec`, `get_applicable_skills`, `get_applicable_rules`.
- `get_core_contract`, `find_shared_component`, `get_api_contract`, `get_design_context`, `get_task_context`.
- `generate_feature`, `validate_feature`, `analyze_impact`, `get_test_requirements`, `get_pending_tasks`.

Read-only scopes explicit; mutation uses same action policy, approval, journals and validation as CLI. No arbitrary filesystem access or implicit permissions from MCP connectivity. Test protocol/capabilities and structured responses. Do not duplicate core logic. Support users who do not need MCP.

## 81. Plugin and extension SDK

Stable versioned extension points for profiles, skills/rules, validators, generators/template engines, wizard types, feature types, workflow steps, AI providers/agents, design renderers/context providers, APIs, SDK managers, CI, commands, fallbacks. `devkit plugin install|list|inspect|update|remove`. Manifest identity/version/compatibility/capabilities/execution/permissions/integrity/license/source. Real Dart-compatible extension strategy: declarative definitions, statically registered Dart extensions, trusted external executables or versioned process protocols; cannot assume dynamic Dart imports in activated CLI. Explicit trust, no automatic remote executable hooks, honest sandbox limitations. Verify compatibility, protocol and trust tests.

## 82. Profile sharing and community

`devkit profile export|import|install|update`, local/Git private or public/versioned packages/approved remote sources. Integrity, compatibility, version pinning, license metadata, trust and explicit updates. Discovery abstraction; initial local/Git distribution is sufficient. Centralized marketplace/backend only future expansion when justified, not a fake search implementation. Mark unimplemented centralized discovery future scope. No publication of private profile without explicit approval.

## 83. Private Read/Write reference profile (conditional on real source)

Preserve actual canonical skills and base contracts if authorized and available. Do not hardcode any of this into universal core, and do not fabricate missing implementation details. Historical decisions are reference constraints to reconcile with actual approved code.

**Read:** ReadAsyncCubit/executeRead; read-only responsibilities, explicit data updates (e.g. copyWith in feature functions), no removed executeMappedRead; StatusBuilder/Skeletonizer/model.initial where appropriate; AppPagify fullscreen list/grid and approved PaginationReadCubit for embedded pagination; explicit cache/invalidation, independent read sections, shared data presentation, skeleton consistency, data formatting, duplicate initial loads, desktop refresh, granular feedback. Use actual latest pagination contracts.

**Write:** WriteAsyncCubit for API writes, plain Cubit for local-only (e.g. RememberedAccountsCubit); preserve chain FeatureScreen -> FeatureCubit -> applicable Read/WriteAsyncCubit -> BaseRepositoryImpl -> BaseRemoteDataSourceImpl -> NetworkService -> DioService when verified. Typed request/response and existing Failure/Result/error feedback; UI-owned post-success actions; shared forms, action semantics, destructive confirmation, action placement, file selection/upload, unsaved changes, granular loading. No new WritePipeline or unauthorized read-after-write/onReadFailure orchestration or removed executeMappedWrite. Do not modify Base CRUD.

**Naming/ownership:** approved `feature_<name>_screen.dart`, `<name>_cubit.dart`, feature-local files, separate login/register etc., no umbrella authentication if disallowed, existing localization/shared components.

**Caching:** historical explicit ObjectBox private response cache and secure storage tokens; explicit keys including resource/user identity when needed, separate list/detail keys, exact detail invalidation, no default TTL or automatic account/company/role/backend/language scopes, no ReadCacheContext, no private temporary document link caching. Historical discussions contain both mandatory ReadParams cacheKey and later plain network-only ReadParams with explicit opt-in caching. Resolve against current code and canonical approved skills; do not guess. Do not reintroduce cacheFallbackKeys, cachePolicy, cacheFallbackOnError, canCacheResponse, preloadCachedData, validCachedData, showCacheFallbackMessage if removed. No repository AccountSession.generation/ReadCacheContext.requestScope guards if removed. Preserve actual cancellation/reset/disposal semantics.

**Async state:** inspect actual constructors and AsyncState nullability/reset/initial data semantics; no removed seed or `_UnchangedData` sentinel; use current copyWith/loading behavior. **Errors:** actual Failure/Result/transport and backend messages/feedback; no parallel error architecture.

**Explicit exclusions:** no unauthorized Base CRUD changes, new request cancellation rules, mandatory master-detail state ownership, WritePipeline, unauthorized read-after-write orchestration, removed cache context/parameters/guards, or cancellation behavior changes. The private profile is blocked if source unavailable; generic public profiles continue. These constraints govern private profile only.

## 84. Private design system skill

Both read/write: Design System Discovery, Design Tokens Enforcement, Shared Scaffold Usage, Shared Widget Ownership, Figma Traceability, Desktop Logical Pixels, Theme Independence, Responsive & Scroll Ownership, Figma context/token optimization. Read: Shared Data Presentation, Skeleton Consistency, Independent Read Sections, Data Formatting & Presentation. Write: Shared Form Composition, Action Semantics, Destructive Action Confirmation, Form Action Placement, File Selection & Upload UI. Retain approved desktop duplicate initial load, unsaved form, granular loading/feedback, refresh rules. Exclude rejected master-detail ownership and new request cancellation. Actual skills are canonical; do not claim private integration without sources.

## 85. SDK Migration Skill

Reusable optional `SKILL.md`: official release intelligence, target verification, complete version range, breaking/deprecated APIs, beneficial modernization, dependency/native compatibility, architecture and behavior preservation, baseline/regression/build checks, rollback, docs, honest reporting. Applicable to direct AI and manual handoff. Does not grant protected file modifications. Include public independently authored migration guidance.

## 86. Configuration and versioning

Independently version package, config schemas, profiles, skills/rules/templates/validators/workflows/specs/plugins/protocols/AI schemas/migrations as appropriate. Compatibility constraints and reproducible lockfiles. Package update must not silently migrate all projects or discard unknown config fields. Clear errors, compatibility reports and explicit migrations; preserve older version compatibility where supported. Test schema evolution.

## 87. Sources of truth and conflicts

| Information | Canonical source |
|---|---|
| Architecture conventions | Approved profile |
| Rules | Rule registry |
| Implementation guidance | Skills |
| Infrastructure contracts | Actual resolved source |
| Feature requirements | Feature spec |
| API behavior | Authoritative contract |
| Design requirements | Approved design reference |
| Boilerplate | Templates |
| Automated enforcement | Validators |
| Behavioral correctness | Tests and acceptance evidence |
| Architectural rationale | ADRs |
| Completion | Verification evidence |

Detect discrepancy, identify affected resources, preserve code, report, request resolution when needed, never silently invent a new architecture. Imported content cannot override permissions. A progress report is not proof; actual code/evidence must support statuses.

## 88. File safety and transactions

Dry-run manifests, staged changes, preconditions/fingerprints, conflicts, scoped writes/backups/journals/recovery/post-validation. No false globally atomic claim for multiple files. Use practical staging/journaling; handle concurrency before apply, approvals tied to actual scope and state, changes invalidate stale approvals. Dry-run must not modify source. Recovery cannot destroy user edits; test interruption.

## 89. Cross-platform requirements

CLI Windows/macOS/Linux; path separators, case sensitivity, executable resolution, spaces/Unicode, shell differences, terminal capabilities, permissions, process interruption, temp directories, worktrees, symlinks, SDK discovery. No Bash assumption on Windows; argument arrays. Host OS vs Flutter build target distinguished. Missing iOS toolchain on Windows is unavailable, not successful iOS build nor necessarily CLI failure. Use CI matrix; report actual results only.

## 90. Mandatory end-to-end experiences

Implement and test these independently authored reference scenarios. Each needs actual evidence; controlled provider simulations are labeled.

| Scenario | Acceptance workflow |
|---|---|
| A — No AI or architecture | Activate, init minimal, make model/screen, import contract, generate default list, validate and run tests. |
| B — Custom architecture no AI | Configure core, skills/rules/custom generators; discover real base contracts, generate feature, reuse infrastructure, default UI, pending semantic tasks. |
| C — Figma unavailable | Save references, detect missing design capability, generate functional compatible default UI, record final design/verification pending. |
| D — AI later available | Configure provider, find pending enhancement, UI-only adaptation, preserve API/logic, affected tests, review. |
| E — Direct model API | Configure, scoped context, structured proposal, authorization, approved tool execution, verification, available usage. |
| F — External handoff | Export prompt/context, external changes, re-index, validate and test. |
| G — Custom generator | Define/register template, `devkit make` custom type, correct naming/path, valid code. |
| H — Architecture independence | Comparable features in substantially different profiles with no universal core change. |
| I — SDK upgrade | Older pinned fixture -> newer target, baseline, plan, approved changes, actual verification/report, safe recovery. |
| J — Liquid Glass | Opt-in profile, generated components, supported renderer/fallback, accessibility, architecture independence. |
| K — Dirty worktree | Preserve staged/unstaged/untracked unrelated work, interrupt and recover safely. |
| L — Core contract change | Refresh registry, identify affected templates/features, invalidate evidence, compatibility report. |

Additional negative tests: missing inputs, unsupported profile, no AI/no network, invalid credentials, rate limits, malformed tool outputs, path escape, permission denial, changed fingerprints, blocked native toolchains. Verify no false success or secret disclosure.

## 91. Test strategy for DevKit

Substantial tests: CLI parse/exit/JSON, interactive/noninteractive wizards, config schemas/migrations, profiles/skills/rules/generators/templates, infrastructure resolution/index, API schemas, default UI/forms/workflows, fallback/negotiation/pending, AI structured outputs/malformed/auth/timeouts/capabilities, permissions/redaction/security, refactor/migration/rollback/transaction, cross-platform paths, plugins/MCP, end-to-end. Use fake executables and controlled fixtures for reproducibility; label simulated vs live. Independently authored Flutter fixtures; test actual generated projects and analyzer/tests/builds where toolchains exist, not only strings. Real assertions, no inflated counts or weakened tests. Run targeted checks per task and broader regressions on shared/public boundaries and milestones. Store exact commands, exit codes, environment and test result artifacts.

## 92. Architecture independence acceptance

At least three independently authored public examples: minimal generic Flutter, Cubit-based (or comparable state management), Riverpod. Private Async CRUD optional if source available. Demonstrate different folder/naming/state/core roles/templates/rules/validators/workflows, custom feature types/generators, same core. No core changes needed to switch supported profiles. Test profile-specific dependencies and protected paths. Do not leak private architecture materials into public examples.

## 93. Canonical capability register

Track all 88 IDs individually; they are responsibilities, not required independent packages/classes. Do not remove, renumber, or silently narrow scope. Map every subrequirement, command, test, dependency, implementation path, evidence, limitation, blocker and remaining task to stable IDs. Implement Appendix A's machine-readable statuses and progress discipline.

### Original C01–C53

| ID | Capability |
|---|---|
| C01 | CLI Foundation |
| C02 | Custom Architecture Profiles |
| C03 | Skill Management |
| C04 | Custom Rules |
| C05 | Architecture Discovery |
| C06 | Architecture Decision Records |
| C07 | Architecture Versioning and Migration |
| C08 | Custom Feature Types |
| C09 | Interactive Feature Wizards |
| C10 | Feature Specifications |
| C11 | Code Generation |
| C12 | Template Extraction and Builder |
| C13 | Project Intelligence |
| C14 | Smart Context |
| C15 | Token Optimization |
| C16 | API Contract Intelligence |
| C17 | Impact Analysis and Dependency Graph |
| C18 | Figma Intelligence |
| C19 | Design System Registry |
| C20 | Component Catalog |
| C21 | Mock Data and Feature Preview |
| C22 | Localization |
| C23 | AI Agent Integration |
| C24 | Agent Orchestration |
| C25 | Agent Guardrails |
| C26 | Agent Sessions and Handoffs |
| C27 | MCP Server |
| C28 | Architecture Validation |
| C29 | Testing Intelligence |
| C30 | Definition of Done |
| C31 | Feature Lifecycle |
| C32 | Security and Privacy |
| C33 | Performance Intelligence |
| C34 | Project Health and Technical Debt |
| C35 | Safe Refactoring |
| C36 | Git and Change Management |
| C37 | Flutter SDK Upgrade |
| C38 | Release Intelligence |
| C39 | Code Modernization |
| C40 | SDK Upgrade Modes |
| C41 | Dependency Upgrade |
| C42 | Native Platform Migration |
| C43 | Migration Verification and Recovery |
| C44 | Profile and Template Modernization |
| C45 | Project Bootstrap |
| C46 | Service and Integration Generators |
| C47 | CI/CD Integration |
| C48 | Release Management |
| C49 | Plugin System |
| C50 | Custom Workflows |
| C51 | Extensibility SDK |
| C52 | Profile Sharing and Distribution |
| C53 | Community Ecosystem |

### Extensions E01–E35

| ID | Capability |
|---|---|
| E01 | Basic Generators |
| E02 | Dynamic Custom Generator Registry |
| E03 | Core Infrastructure Configuration |
| E04 | Core Infrastructure Discovery |
| E05 | Infrastructure Contract Registry |
| E06 | Infrastructure Role Mapping |
| E07 | Core-First Implementation |
| E08 | Core Contract Change Detection |
| E09 | External Shared Package Support |
| E10 | Extensible Design Languages |
| E11 | Liquid Glass Design Profile |
| E12 | Adaptive Design Rendering |
| E13 | Liquid Glass Accessibility and Performance |
| E14 | Hybrid AI Architecture |
| E15 | Local Coding Agent Integration |
| E16 | Bring Your Own API Key |
| E17 | Local Model Integration |
| E18 | Task-Based Model Routing |
| E19 | Structured AI Decisions |
| E20 | Controlled Action Execution |
| E21 | AI Optional Architecture |
| E22 | Capability Negotiation |
| E23 | Deterministic Fallback Registry |
| E24 | Schema-Driven Default UI |
| E25 | Schema-Driven Forms |
| E26 | Declarative Business Behaviors |
| E27 | Progressive Implementation |
| E28 | Feature Enhancement |
| E29 | Pending Enhancement Tracking |
| E30 | Non-Destructive UI Replacement |
| E31 | Manual Implementation |
| E32 | Portable AI Handoff |
| E33 | Deferred AI Execution |
| E34 | Partial Verification Reporting |
| E35 | Built-In Minimal Profile |

## 94. Dependency-aware implementation roadmap

Phases are execution order, not permission to drop later scope. Split into small testable task IDs; use sub-agents for independent work per Appendix B. Security, file safety, testing and continuity are foundational, not postponed to later phases.

| Phase | Deliverables |
|---|---|
| 0 — Discovery | Repo/environment, reference extraction where authorized, public/private boundary, schemas, capability register, module contracts, threat model, plan, continuity files and initial persisted checkpoint. |
| 1 — Foundation | CLI/config/discovery, file safety, capability registry, profiles/skills/rules/versions. |
| 2 — Core and generation | Core roots/contracts/roles, basic/custom generators/templates, wizards/specs. |
| 3 — Deterministic implementation | Minimal profile, API-backed generation/default UI/forms/declarative behaviors/fallback/progressive/pending. Implement prerequisite API parsing and core discovery before consuming them. |
| 4 — Intelligence | Incremental AST/index, contract changes, context/token optimization, full API intelligence/impact/design registry. |
| 5 — Quality | Validators/tests/guardrails/DoD/lifecycle/ADRs/evidence. |
| 6 — AI | Adapters/BYOK/local models/routing/structured decisions/actions/orchestration/handoff/deferred. |
| 7 — Design | Figma/design profiles/Liquid Glass/adaptive rendering/visual checks/catalog/preview/enhancement. |
| 8 — SDK evolution | SDK/release intelligence/modes/dependencies/modernization/native/recovery/ecosystem. |
| 9 — Maintenance | Refactor/Git/l10n/security/performance/health/services/bootstrap/CI/release. |
| 10 — Extensions | Workflows/public SDK/plugins/MCP/profile distribution/discovery abstraction. |
| 11 — Distribution | Audit all capability IDs, cross-platform CI/integration tests/examples/docs/activation/security/GitHub/publication readiness. |

Continue through full feasible scope; do not stop at MVP or phase 1. If real blockers or execution limits occur, checkpoint and leave actionable next tasks. Centralized community marketplace is explicitly future scope; local/Git sharing and discovery abstraction are in scope now. Never declare the full product complete prematurely.

## 95. Documentation

Professional README with quick start, install, simple commands and value proposition. Complete docs: existing/new setup, core roots/contracts, profiles/skills/rules/generators/templates/wizards/workflows, API, design/Figma/Liquid Glass, default UI/forms/no-AI, providers/BYOK/local models/handoff/enhancement, validation/tests, SDK/profile migration, plugins/MCP, security/troubleshooting/limitations, contribution/examples/changelog. Command reference must reflect actual implemented grammar/options. Label stable/experimental/partial/provider-dependent/platform-dependent/planned. Examples run as documented. Keep task-specific evidence and canonical progress docs separate from public end-user docs.

## 96. Package distribution

Verify package/executable availability/conflicts, SDK constraints, dependencies/licenses, metadata/executable declaration/resources, docs/package contents/public API. Test local activation:

```bash
dart pub global activate --source=path .
devkit --version
devkit --help
devkit doctor
```

Test outside checkout: bundled templates/profiles, config and actual generation. Target eventual `dart pub global activate flutter_devkit` after publication. Run current supported pub publication dry-run, inspect archive for secrets/private materials. Do not publish to pub.dev without separate explicit approval. Propose appropriate license and verify third-party compatibility; do not assume owner selected one. Report name conflicts and alternatives if needed.

## 97. GitHub repository and publication

Prepare source, public examples, tests, CI, docs, README, changelog, contribution, approved license, gitignore, security. Connected repo is canonical and remains private until explicit public release approval. Before remote persistence/public release, review tracked diff for secrets/private sources/API/Figma, license, remote identity, auth, visibility and authorization. Push only to authorized branch or supported PR; verify actual remote ref/commit. No force-push, overwrite unrelated repo, or merge without authority. If direct pushing unavailable, use supported Codex PR workflow; tell owner which PR/branch needs merging or selection. If remote persistence unavailable, report local-only changes precisely. Public release after privacy/license approval, private canonical specification retained separately if sensitive. Never claim GitHub push succeeded without confirmation.

## 98. Final verification

Dart format/analyze/unit tests, CLI integrations/generated project tests, profiles/generators/infrastructure/security/fallback/recovery/architecture independence/SDK migration/activation/publication dry-run. Windows/macOS/Linux CI matrix actual jobs; mark pending/unavailable as unverified. Live provider smoke tests only with authorized credentials, otherwise controlled adapter contract tests labeled simulated. Verify actual supported host/target builds and design renders; no fabricated coverage/results. Review all 88 IDs and docs against evidence.

## 99. Final delivery report

Report product/version/executable/host/platform/profile/integration support; architecture boundaries/graph/extensions/public-private/config/security; per C/E capability implementation status, paths, tests, limitations/evidence; actual test counts, passes/failures/skips, analyzer/build/CI; AI authentication/capabilities/tools/usage/fallback; complete deterministic fallback coverage and verified no-AI API UI/form then later enhancement preserving behavior; actual SDK range/transforms/compatibility/recovery/native limits; installation and GitHub URL/verified remote commit/visibility/pub.dev readiness/approvals; unresolved work/blockers. Distinguish implemented+verified, implemented-live pending, partial, blocked, and approved future scope. No generic success hiding gaps. Reports must be reproducible and linked to source revision.

## 100. Final execution instructions

Begin now. Inspect repository/workspace and canonical reference sources if available, establish public/private boundary, verify tools/deps, persist master and continuity docs, create plan/capability register/test strategy, establish interfaces, then implement immediately. Use cost-aware sub-agents per Appendix B. Deterministic first, reuse infrastructure, no AI/Figma/Liquid Glass/architecture mandatory, no needless central services, no placeholders, no unsafe shortcuts. Missing AI -> best reliable fallback, preserve work, record pending, enhance later. Keep moving through independent tasks with checkpoints and verified progress. Deliver real value from `devkit make model user` through `devkit make read feature`, `devkit feature enhance properties --ui`, `devkit validate --deep`, `devkit upgrade flutter --mode modernize`.

Build, test, document, verify and prepare a production-grade architecture-agnostic, AI-optional, extensible Flutter engineering toolkit supporting the entire development lifecycle without imposing a specific architecture or requiring an AI subscription.

---

# Part II — Execution addenda (mandatory)

## Appendix A — Persistent implementation, checkpoint, and cross-account continuity protocol

### A1. Objective and source of truth

The project will span multiple Codex sessions, accounts, agents and environments. Usage limits, context exhaustion, interruption and account changes must not require the owner to resend the master prompt or explain history. GitHub is the durable source of requirements, progress, decisions, verification, code and continuation state. Do not depend on conversation history, account-specific memory, or temporary cloud files. Source code and actual evidence take precedence over stale summaries, but never silently discard approved requirements.

Save the full V3 consolidated master including sections 1–100, all C01–C53 and E01–E35 IDs, all appendices and approved amendments under `docs/project/MASTER_SPECIFICATION.md`. Do not replace with a summary. If previous canonical V2 exists, preserve it in revision history and reconcile any gaps; explicitly report missing or conflicting original wording rather than inventing content. Amendments have stable IDs and link to relevant capabilities and decisions. Keep sensitive reference materials private. If a public release requires a sanitized specification, retain complete authorized private version and document the boundary.

### A2. Mandatory repository management files

```text
AGENTS.md
docs/project/
  MASTER_SPECIFICATION.md
  IMPLEMENTATION_PLAN.md
  CAPABILITY_REGISTRY.yaml
  PROGRESS.md
  NEXT_TASKS.md
  HANDOFF.md
  ARCHITECTURE_DECISIONS.md
  VERIFICATION_REPORT.md
  BLOCKERS.md
  CHANGE_HISTORY.md
  COMMAND_REGISTRY.md
  REQUIREMENTS_TRACEABILITY.md
  reports/
```

Maintain alongside real source, not optional docs. Use machine-readable canonical registry and derive summary counts/views where practical, avoiding redundant manual copying. Keep handoff concise, current and actionable. Record exact source revision/fingerprints and evidence artifact references (no secrets). Long logs stay in relevant report artifacts; concise summaries link to them.

### A3. Root AGENTS.md

Create a concise durable bootstrap for any incoming AI agent:

1. Inspect current repo, intended branch, Git status and latest remote checkpoint/PR.
2. Read root instructions completely, then HANDOFF, PROGRESS, NEXT_TASKS and BLOCKERS.
3. Load relevant CAPABILITY_REGISTRY entries and dependencies; use task traceability to load only applicable master sections, amendments, ADRs, commands, evidence, source and tests.
4. Reconcile actual state and interrupted changes; verify targeted baseline; select next executable task.
5. Follow all cross-cutting safety/privacy/architecture/AI-optional constraints and the cost-aware sub-agent policy.
6. Implement, test, update registry and handoff, persist checkpoint and verify remote availability; continue automatically.

Explicitly prohibit restarting/recreating completed modules, needless full discovery, unauthorized public release and trusting stale progress. Do not copy the entire master into AGENTS.md. Link to canonical sections and mandatory guardrails. Record nested AGENTS.md only when useful and consistent with root.

### A4. Machine-readable capability registry

All 88 IDs from section 93 tracked individually. Preserve requirements, not merely names. Each entry includes:

```yaml
id: E24
name: Schema-Driven Default UI
specification_refs: ["34", "49", "90:C"]
priority: P0
phase: 3
dependencies: [E04, C10, C16]
status: not_started
subrequirements:
  - id: E24.1
    requirement: Generate a schema-driven list using compatible existing components.
    status: not_started
implementation_paths: []
commands: []
tests: []
verification:
  status: not_run
  evidence: []
  source_revision: null
limitations: []
blockers: []
remaining_tasks: []
next_action: Define and implement the accepted schema presentation contract.
```

Example only; derive actual dependencies and task statuses from implementation. Status enum: `not_started`, `planned`, `in_progress`, `partially_implemented`, `implemented_unverified`, `verified`, `blocked`, `live_verification_pending`, `approved_future_scope`. Evidence records command, result/exit code, environment, date, relevant source revision or fingerprints, report location. Verified requires all applicable required subrequirements/evidence. If live verification unavailable, contract tests do not turn it into verified live support. Track implementation and verification separately where useful. Partial does not count complete. Never delete entries because difficult or blocked.

### A5. Implementation plan, progress, next tasks

`IMPLEMENTATION_PLAN.md`: dependency-aware tasks with stable task ID, capability/subrequirement IDs, description, prerequisites, expected deliverables, allowed scope, acceptance criteria, tests, status. Small independent reviewable units rather than indivisible huge phases; identify dependencies and critical path. Map scope to capability register.

`PROGRESS.md`: current phase, registry-derived counts, completed/partial/active/pending/blocked, actual verification, project health, remaining scope; no invented percentages. Mark separately verified and live-pending. `NEXT_TASKS.md`: ordered actionable queue with task ID/IDs, priority, exact objective, dependencies, files, inputs, expected outputs, acceptance and exact verification commands. Explicit first dependency-ready task and independent alternatives. Blocked task must not stop unrelated work. `BLOCKERS.md`: reason, impact, attempted safe alternatives, required owner action or environment, fallback, dependency-ready work. `COMMAND_REGISTRY.md`: actual CLI commands/flags and tested status. `REQUIREMENTS_TRACEABILITY.md`: spec section/ID -> implementation/test/evidence references. `CHANGE_HISTORY.md`: meaningful changes and checkpoints, not verbose chat transcripts.

### A6. Mandatory compact HANDOFF.md

Keep a self-contained current handoff, preferably short (about 1–3 pages of text, expand only for real need), with:

- Repository, intended branch/PR, last persisted checkpoint ref, phase, last completed task and current active task. Avoid impossible self-referential commit hashes: use parent/checkpoint task ID and confirm actual remote commit separately.
- Recently completed capabilities, important changes, files and verification evidence.
- Partial/incomplete work, existing failures, limits, pending enhancements, blocked tasks and safe alternatives.
- Exact next task, related IDs, files/tests to inspect, applicable master sections and ADRs, verification commands and deliverables.
- Safety: protected paths, approvals, external dependencies, environment/toolchain/provider limitations, known dirty-worktree context.
- Remote checkpoint status and how to resume (branch or PR), what is local-only if any.

Do not include secrets or huge source copies. A new agent must recover from this without reading old chats. Handoff is a guide; actual Git/source/evidence remains authoritative.

### A7. Incremental checkpoints (not end-of-session only)

Usage limit can end a session unexpectedly; never defer all progress to the final message. Before starting a substantial unit, mark active task and scope and persist task intent in a safe checkpoint where appropriate. After each meaningful bounded implementation unit (and at safe intermediate boundaries of a long task):

1. Complete or explicitly document partial state.
2. Run relevant formatting/analyzer/tests/acceptance and inspect diff.
3. Update registry/subrequirements, plan, progress, evidence, blockers, queue, handoff, decisions/commands/traceability as applicable.
4. Create meaningful scoped Git commit containing code and matching tracking state; do not include unrelated user changes.
5. Persist through the authorized remote branch or supported PR mechanism; verify remote ref/commit or PR head. If direct push unsupported, use available Codex workflow and tell owner the exact PR/branch/commit to continue from.
6. Continue the next task; do not wait for owner after each ordinary approved checkpoint.

Checkpoint as early as possible before large work, use smaller batches for riskier or long-running operations. Do not claim unpushed commit is accessible to another account. If remote persistence is blocked, explicitly report that limitation and preserve reviewable patch/branch where supported. Do not force-push or bypass permission restrictions. A PR is not automatically merged; the next session must use its actual persisted head or approved merged branch. Never falsely claim automated remote pushes are supported.

### A8. Interruption and recovery

Assume interruption from limit, context, network, session, account, environment/process. On resume: inspect Git, identify latest persisted checkpoint, compare doc/source/evidence, detect incomplete operations, verify affected code, safely recover, continue next valid task. Never assume previous temporary workspace or unpushed modifications are recoverable. Do not destroy dirty worktree or mark interrupted work complete. If tracking missing/stale, reconstruct from actual history/tests/source and available canonical spec; flag missing requirements rather than fabricate. Continue independent documented tasks.

### A9. Context and token efficiency

Progressive reading: AGENTS and current handoff, next task, relevant registry entries/sections/ADRs, scoped source/tests. Full master available but not reloaded for every task/worker; no project-wide scans or historical test reruns without reason. Use traceability index and public signatures. Preserve mandatory cross-cutting rules. Record summaries as durable facts/evidence, not vague chat recollections. Broader tests at shared-interface changes, phase and release gates. Track provider usage only when exposed; otherwise label estimates or unknown.

### A10. ADRs and concurrent agents

Record decisions with ID/context/accepted rationale/rejected alternatives/affected IDs/implementation consequences. Proposed changes separate from accepted. Do not reverse approved decisions solely due to session change. Assign explicit task ownership/file scopes, shared interface decisions before parallel work, avoid overlap, integrate and verify centrally. One canonical registry/status; workers report deltas instead of concurrently overwriting central docs. Preserve a single authoritative continuation branch or clear PR sequence.

### A11. Final continuity acceptance

At any time, a new authorized agent/account on the correct persisted branch can determine product requirements, decisions, actual implementation, verification, incomplete/blocked tasks, exact next work, relevant files and safe resume process. Project independent of specific account/session/provider. Test a simulated handoff using a fresh task context and remote checkpoint instructions; do not need previous chat. Implement this protocol immediately, then continue full product work. Do not stop after writing tracking docs.

---

## Appendix B — Mandatory cost-aware sub-agent orchestration for building DevKit

This appendix governs Codex's implementation of this repository, not only DevKit's eventual multi-agent product feature. The owner explicitly requests sub-agents to reduce unnecessary repeated context processing and improve parallel throughput. Sub-agents do not inherently lower total billed usage; avoid duplication and measure actual usage where exposed. Do not attempt to bypass provider usage limits or permissions.

### B1. Capability preflight and authority

- Detect whether the actual Codex Cloud environment supports spawning sub-agents, concurrent workers, worktrees, separate task sandboxes, model/effort selection, structured results, usage reporting, and remote persistence. Use only supported interfaces. Do not invent tool names, flags, agent instances or usage metrics.
- When supported and beneficial, actively delegate independent, bounded implementation/research/test work to sub-agents. If unsupported, execute sequentially with the same scoped context, task ownership and checkpoint protocol; record the limitation. Do not block or pretend agents were used.
- The primary agent is the coordinator and sole canonical status owner: architecture, contracts, task DAG, risk/approvals, integration, verification, registry/handoff and remote checkpoint. Delegation does not transfer authorization for publishing or sensitive changes.

### B2. Lean team structure and adaptive concurrency

Start with a small batch (normally two or three concurrent workers only when independent; reduce to one for shared work, increase only if evidence and environment justify it). This is a suggested local coordination budget, not a claimed provider-side cap.

Roles may include:

| Role | Scope |
|---|---|
| Coordinator / primary | Shared contracts, dependency ordering, integration, approval, canonical docs, checkpoints. |
| Implementation worker | One bounded task or coherent module slice with owned paths and tests. |
| Test / verification worker | Independent test cases, negative tests, scoped test execution; read-only review unless assigned test paths. |
| Research worker | Verify a narrow current external API/SDK/license/protocol question with source URLs and minimal output. |
| Review worker | Targeted high-risk diff/contract/security review; findings and evidence only unless authorized. |

Do not start every role on every task. Reuse a worker's existing scoped context when available; no recursive agent spawning by default. No multiple workers independently planning the same project or reimplementing the same capability. Prefer deterministic tools for search, AST, formatting, fixture generation and test execution. Avoid using a reasoning agent merely to run a simple command.

### B3. Dependency-aware delegation and waves

Define shared interfaces centrally before parallel implementation. Decompose phases into non-overlapping tasks with dependency DAG. Only delegate when prerequisites are sufficiently stable.

Illustrative waves (adjust based on actual code, not mandatory parallelism):

- Foundation: coordinator owns configuration/schema/task/transaction contracts; workers implement separate CLI and profile/skills/rules slices after contracts stabilize, with disjoint files.
- Generation: core discovery/role bindings and template/wizard/spec work can run independently where shared interfaces are pinned. Integrate before API-driven generation.
- Intelligence: API parsing/diff, index/query, design registry can use separate paths; shared index schema changes remain coordinated.
- Deterministic behavior: schema UI/forms and workflow/fallback/verification tasks depend on real contracts; test worker verifies no-AI generated examples. Do not duplicate a generator in two modules.
- AI: provider-specific adapters can run independently after common capability/action interface established; central policy reviewed separately. Design/Figma and SDK intelligence research can be narrowly delegated without conflicting writes.
- Maintenance/extension: platform and provider adapters with isolated path ownership; centralized integration and security review at public interfaces.

Before each wave, ensure durable checkpoint/active task records; integrate each independently completed task rather than leaving all work unpublished until the end of a huge phase. Parallelism can reduce wall-clock time but may increase tokens; choose based on complexity and budget.

### B4. Minimal task packet (required for every delegation)

Do not send the entire 100-section master, entire repo or all skills to each worker. Supply a compact task packet referencing canonical paths and IDs. Example:

```yaml
task_id: T-023
capability_ids: [E24, C11]
objective: Implement deterministic list presentation for a reviewed response schema.
master_sections: [30, 34, 49, 55, 90]
adr_refs: [ADR-004]
required_cross_cutting_rules:
  - architecture_agnostic
  - ai_optional
  - core_first
  - protect_existing_code
  - evidence_based_verification
allowed_write_paths:
  - lib/src/presentation/schema_list_generator.dart
  - test/presentation/schema_list_generator_test.dart
read_refs:
  - lib/src/infrastructure/role_registry.dart
  - lib/src/api/schema.dart
forbidden_changes:
  - shared_contract_changes_without_coordinator
  - unrelated_dependencies
  - central_tracking_documents
acceptance:
  - Reuse compatible registered components.
  - Generate safe default list without AI.
  - Do not display sensitive fields automatically.
verification:
  - targeted_test_command_to_be_resolved_from_actual_repo
output: concise_patch_summary_and_actual_evidence
```

Example identifiers/paths are illustrative, not assertions of existing code. Include actual dependencies, input/output contracts, permitted tools, exact acceptance cases, relevant failure conditions and explicit stop condition. Worker requests clarification/context expansion from coordinator only when necessary. Mandatory guardrails never trimmed. Keep worker outputs compact: task ID, changed files, implementation summary, tests/exit results, limitations, unresolved dependencies, proposed decisions (not automatically accepted), next integration step. Link code/reports instead of pasting huge code or logs.

### B5. Work isolation and integration

- Use disjoint file ownership or supported isolated worktrees/branches. If shared files are unavoidable, serialize edits or assign a single owner. No simultaneous incompatible edits, no separate workers editing `CAPABILITY_REGISTRY.yaml`, `HANDOFF.md`, common public contracts or dependency manifest without coordination.
- Worker may not commit unrelated user changes, force-push, publish, change repository visibility, add unapproved dependencies, rewrite protected core or execute untrusted hooks. Respect provider/environment boundaries.
- Coordinator validates actual diff and integration, reruns targeted affected tests, records verified status only with evidence, and checkpoints remotely through allowed workflow. Worker self-report is not proof; check artifacts and source.
- If a worker fails or is interrupted, preserve safe partial artifacts where available, record state, reassign only remaining work. Avoid rerunning already verified tasks. If work is local-only, report recoverability limit.

### B6. Token and usage optimization rules

1. Progressive context: start with handoff + task packet + referenced sections and signatures; expand only if required. Do not reread whole master or source tree per worker.
2. One coordinator planning pass and reusable shared contracts/ADRs; do not ask every worker for its own complete plan.
3. Deterministic before AI; use AST/index/grep/path queries, exact docs and scoped diffs. Cache verified discovery facts and provider docs by version/fingerprint.
4. Use cheaper/faster supported model or lower effort for narrow classification/research/scaffolding where selectable; reserve deeper reasoning for complex contracts, security and difficult migrations. Do not assume any named model, setting, or pricing is available. Do not switch provider or incur additional cost without applicable policy.
5. Batch related tasks with shared context; do not over-split trivial tasks. Use small parallel waves and stop idle/redundant workers. No repeated project-wide scans, full test suites, or large result copies unless justified.
6. Limit repair loops (suggested max 2 targeted attempts before diagnosing/blocker and reassessing; raise only with justified need). Avoid unbounded back-and-forth. Preserve work at safe checkpoint boundaries.
7. Run targeted tests per task; broad regressions when shared interfaces, security, integration, platform support or release gates change. Do not skip required tests to save tokens.
8. Maintain compact evidence and summaries on disk; use actual source and logs as needed. Avoid enormous chat progress narratives.
9. If actual usage is available, track per-task/per-agent requests, input/output tokens and cost; distinguish measured vs estimated vs unavailable. Do not fabricate token savings or promise sub-agents lower total usage. Prefer sequential work if delegation overhead exceeds benefit.
10. Respect existing account limits, provider access, sandbox, secrets and authorization. When limits approach or execution may stop, prioritize a safe durable checkpoint and exact next task rather than opening a large new wave. Do not rely on detecting limits if the environment does not expose them.

### B7. Coordinator execution loop

```text
Restore latest valid remote checkpoint
  -> Load minimal relevant context and reconcile actual state
  -> Select dependency-ready task(s)
  -> Freeze shared contracts, assign non-overlapping ownership
  -> Persist active work intent
  -> Run independent sub-agents where supported and useful
  -> Integrate and verify each completed slice
  -> Update registry/evidence/handoff/queue
  -> Persist and verify authorized GitHub checkpoint / PR head
  -> Repeat until full feasible scope is implemented or genuinely blocked
```

Do not treat a wave's completion as the end of the project. Track blocked live integrations separately and keep implementing independent capabilities. If all remaining work is blocked, report exact prerequisites, verification needed, and next actions. No meaningless activity solely to use sub-agents.

---

## Appendix C — Cross-agent continuation protocol (second account or new session)

This is the mandatory resume behavior; no previous chat is required. A fresh agent with repo access should receive the short launch instruction at the end of this appendix.

### C1. Restore Git state

Inspect intended repo and branch, latest commits/remote checkpoint, relevant PRs, incomplete/conflicting changes. Do not assume previous temporary workspace or unpushed modifications exist. Preserve user changes. If branch ambiguous, use persisted handoff and remote refs; ask only if required to avoid unsafe conflicting work. Do not merge or overwrite PRs without authority.

### C2. Load persistent context

Read root AGENTS.md, HANDOFF.md, PROGRESS.md, NEXT_TASKS.md, BLOCKERS.md. Load relevant CAPABILITY_REGISTRY entries and dependencies. Selectively inspect MASTER_SPECIFICATION sections, implementation plan, ADRs, verification, traceability, command registry and approved amendments. No full master or project-wide discovery per session if targeted context sufficient. Mandatory rules still apply.

### C3. Reconcile reality

Compare relevant docs with source, Git history, tests, evidence and dependencies. Identify actual verified work, partial work, interrupted tasks, stale evidence and baseline failures. Correct tracking based on evidence. Do not assume missing historical content or claim unrecoverable local-only work was restored.

### C4. Select and prepare next task

Priority: recover interrupted safe work; fix regressions; finish partially implemented dependency-ready capabilities; continue next dependency-ready task; skip truly blocked tasks and proceed independently. Do not redo verified work without defect or changed requirement. Load only related spec sections/ADRs/contracts/skills/rules/source/tests/acceptance. Establish targeted baseline, allowed paths, existing failures. Broader regression for shared code/public contracts/release gates.

### C5. Execute, verify, persist, repeat

Resume immediately, not just a plan. Follow all 88 IDs and amendments. Use Appendix B cost-aware sub-agents only where supported and helpful. Implement, format, analyze, relevant tests, acceptance/diff/protected paths; actual evidence and simulated/live distinction. Update all applicable tracking files, exact next task, meaningful scoped commit; persist authorized remote branch or supported PR, verify remote ref. Repeat automatically while independent work remains. Do not stop after a single task or phase. When blocked, fallback/record/continue. If docs missing, reconstruct from real history and available spec, explicitly report unrecoverable requirements. Do not fabricate.

### C6. Short launch instruction for any later account

Copy only the following text into a new Codex task connected to the correct repository and branch/PR checkpoint:

```text
Continue Flutter DevKit from the latest remotely persisted GitHub checkpoint.
This is a continuation, not a new project. Read root AGENTS.md and follow
Appendix C of docs/project/MASTER_SPECIFICATION.md. Read HANDOFF.md,
PROGRESS.md, NEXT_TASKS.md, BLOCKERS.md, and relevant CAPABILITY_REGISTRY.yaml
entries. Reconcile against actual Git/source/tests and load only the master
sections, ADRs and files needed for the next dependency-ready task.
Resume implementation immediately. Use cost-aware sub-agents per Appendix B
where supported; do not duplicate discovery or reimplement verified work.
After each bounded task, verify results, update tracking and handoff, and
persist a reviewable checkpoint through the authorized GitHub workflow.
Continue the full agreed scope, not only the MVP. If blocked, record the
blocker and fallback and continue independent work. Never fabricate progress.
```

---

## Appendix D — Codex Cloud environment and publication boundaries

The task is initiated from ChatGPT on mobile, using a connected GitHub repository and Codex Cloud. Do not assume access to the owner's personal computer, local paths, Flutter Base, private skills or projects. Do not require the owner to use desktop CLI for development. The connected repo/authorized branch is the primary persistent workspace. Build the universal package independently with synthetic reference projects and profiles. Install required Dart/Flutter tooling only within available environment permissions and supported network/setup controls; record unavailable tools. Use CI for actual cross-platform verification. No assumption all native targets can build in the cloud host. No fake live providers or native rendering results. Preserve the separate private reference profile as conditional scope pending actual approved materials.

Use supported GitHub branch and PR mechanisms. The owner connected GitHub, but this does not guarantee direct push permission, a persistent worker workspace, public visibility approval, or license selection. Keep repository private until public release is explicitly approved, do not publish private content or pub.dev without approval. If repo already contains work, inspect and resume rather than scaffold over it. Record actual PR link/head ref/commit for cross-account continuation; remote persistence must be verified, not assumed from local Git commit. If a task cannot persist code or docs remotely until the supported PR is created or accepted, clearly identify that requirement to the owner. Do not depend on the original account's cloud session.

---

## Final instruction to Codex

Start by saving this full document and establishing the continuity files and first safe persisted checkpoint. Verify the environment, plan dependency-ready implementation units, coordinate scoped sub-agents where available and useful, then build the entire feasible agreed product. Keep the source, tests, evidence, 88 capability IDs and exact next task synchronized with each checkpoint. Preserve AI-optional deterministic functionality, public/private separation, core reuse, safe enhancement and all architecture guarantees. Continue until the complete feasible scope is delivered or genuine limitations require a clearly documented continuation. Do not stop after documentation or planning. Proceed now.
