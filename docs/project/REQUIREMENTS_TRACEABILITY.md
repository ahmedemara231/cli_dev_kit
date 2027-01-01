# Requirements traceability

The full wording of every requirement is in [the master specification](MASTER_SPECIFICATION.md). The capability registry holds scoped acceptance, source paths, tests and evidence. Every section remains in scope, including cross-cutting requirements with no single owning capability.

| Section | Subject | Capability IDs |
| --- | --- | --- |
| [1](MASTER_SPECIFICATION.md#1-your-role-and-mission) | Your role and mission | Cross-cutting |
| [2](MASTER_SPECIFICATION.md#2-product-objectives) | Product objectives | Cross-cutting |
| [3](MASTER_SPECIFICATION.md#3-mandatory-engineering-principles) | Mandatory engineering principles | Cross-cutting |
| [4](MASTER_SPECIFICATION.md#4-initial-discovery) | Initial discovery | Cross-cutting |
| [5](MASTER_SPECIFICATION.md#5-public-product-and-private-architecture-separation) | Public product and private architecture separation | C32 |
| [6](MASTER_SPECIFICATION.md#6-high-level-architecture) | High-level architecture | C51 |
| [7](MASTER_SPECIFICATION.md#7-technology-stack) | Technology stack | Cross-cutting |
| [8](MASTER_SPECIFICATION.md#8-repository-structure) | Repository structure | Cross-cutting |
| [9](MASTER_SPECIFICATION.md#9-cli-foundation) | CLI foundation | C01 |
| [10](MASTER_SPECIFICATION.md#10-project-initialization-and-configuration) | Project initialization and configuration | C01, E03 |
| [11](MASTER_SPECIFICATION.md#11-architecture-profiles) | Architecture profiles | C02, C52 |
| [12](MASTER_SPECIFICATION.md#12-skill-management) | Skill management | C03 |
| [13](MASTER_SPECIFICATION.md#13-rules-engine) | Rules engine | C04, C28 |
| [14](MASTER_SPECIFICATION.md#14-core-infrastructure-configuration) | Core infrastructure configuration | E03, E09 |
| [15](MASTER_SPECIFICATION.md#15-core-infrastructure-discovery-and-registry) | Core infrastructure discovery and registry | E04, E05, E09 |
| [16](MASTER_SPECIFICATION.md#16-infrastructure-role-mapping) | Infrastructure role mapping | E05, E06 |
| [17](MASTER_SPECIFICATION.md#17-core-first-generation-and-implementation) | Core-first generation and implementation | C11, E03, E04, E05, E06, E07, E08, E09 |
| [18](MASTER_SPECIFICATION.md#18-basic-code-generation) | Basic code generation | C11, E01 |
| [19](MASTER_SPECIFICATION.md#19-custom-generator-registry) | Custom generator registry | C08, C11, E02 |
| [20](MASTER_SPECIFICATION.md#20-template-engine-and-extraction) | Template engine and extraction | C11, C12, E02 |
| [21](MASTER_SPECIFICATION.md#21-custom-feature-types) | Custom feature types | C08 |
| [22](MASTER_SPECIFICATION.md#22-interactive-feature-wizards) | Interactive feature wizards | C09 |
| [23](MASTER_SPECIFICATION.md#23-feature-specifications) | Feature specifications | C09, C10 |
| [24](MASTER_SPECIFICATION.md#24-architecture-discovery) | Architecture discovery | C05 |
| [25](MASTER_SPECIFICATION.md#25-project-intelligence-and-indexing) | Project intelligence and indexing | C05, C13, E04, E08 |
| [26](MASTER_SPECIFICATION.md#26-smart-context-engine) | Smart context engine | C03, C14, C15 |
| [27](MASTER_SPECIFICATION.md#27-token-optimization) | Token optimization | C15 |
| [28](MASTER_SPECIFICATION.md#28-api-contract-intelligence) | API contract intelligence | C16 |
| [29](MASTER_SPECIFICATION.md#29-impact-analysis-and-dependency-graph) | Impact analysis and dependency graph | C13, C17, C35, E08 |
| [30](MASTER_SPECIFICATION.md#30-design-system-intelligence) | Design system intelligence | C19, E10 |
| [31](MASTER_SPECIFICATION.md#31-extensible-design-languages) | Extensible design languages | C19, E10, E11, E12 |
| [32](MASTER_SPECIFICATION.md#32-liquid-glass-support) | Liquid Glass support | C33, E11, E12, E13 |
| [33](MASTER_SPECIFICATION.md#33-figma-integration) | Figma integration | C18 |
| [34](MASTER_SPECIFICATION.md#34-default-ui-generation-mandatory-p0) | Default UI generation (mandatory P0) | E07, E24, E35 |
| [35](MASTER_SPECIFICATION.md#35-default-form-generation) | Default form generation | E25 |
| [36](MASTER_SPECIFICATION.md#36-declarative-business-workflows) | Declarative business workflows | C50, E26 |
| [37](MASTER_SPECIFICATION.md#37-component-catalog-and-preview) | Component catalog and preview | C20, C21 |
| [38](MASTER_SPECIFICATION.md#38-mock-data) | Mock data | C21 |
| [39](MASTER_SPECIFICATION.md#39-localization) | Localization | C22 |
| [40](MASTER_SPECIFICATION.md#40-hybrid-ai-architecture) | Hybrid AI architecture | C23, E14, E21 |
| [41](MASTER_SPECIFICATION.md#41-ai-integrations) | AI integrations | C23, E14, E15, E16, E17 |
| [42](MASTER_SPECIFICATION.md#42-ai-interfaces) | AI interfaces | C23, E14, E15, E16, E17 |
| [43](MASTER_SPECIFICATION.md#43-ai-setup-and-model-routing) | AI setup and model routing | C23, E15, E16, E17, E18, E22 |
| [44](MASTER_SPECIFICATION.md#44-structured-ai-decisions) | Structured AI decisions | E19 |
| [45](MASTER_SPECIFICATION.md#45-controlled-action-execution) | Controlled action execution | C25, E19, E20 |
| [46](MASTER_SPECIFICATION.md#46-ai-orchestration-engine-product-feature) | AI orchestration engine (product feature) | C24, C26 |
| [47](MASTER_SPECIFICATION.md#47-ai-optional-architecture) | AI-optional architecture | E21, E31, E33 |
| [48](MASTER_SPECIFICATION.md#48-deterministic-fallback-registry) | Deterministic fallback registry | E23 |
| [49](MASTER_SPECIFICATION.md#49-mandatory-fallback-matrix) | Mandatory fallback matrix | C12, C21, C22, E21, E23, E24, E25, E26, E31 |
| [50](MASTER_SPECIFICATION.md#50-capability-negotiation) | Capability negotiation | C18, E12, E18, E22 |
| [51](MASTER_SPECIFICATION.md#51-progressive-implementation) | Progressive implementation | C31, E27, E29 |
| [52](MASTER_SPECIFICATION.md#52-feature-enhancement) | Feature enhancement | E28, E29, E30, E31 |
| [53](MASTER_SPECIFICATION.md#53-handoff-and-deferred-tasks) | Handoff and deferred tasks | C14, C26, C31, E28, E29, E31, E32, E33 |
| [54](MASTER_SPECIFICATION.md#54-built-in-minimal-profile) | Built-in minimal profile | E01, E35 |
| [55](MASTER_SPECIFICATION.md#55-architecture-validation) | Architecture validation | C04, C28, E34 |
| [56](MASTER_SPECIFICATION.md#56-ai-visual-validation) | AI visual validation | C18, C20, C28, E13 |
| [57](MASTER_SPECIFICATION.md#57-guardrails) | Guardrails | C25, C32, E20, E30 |
| [58](MASTER_SPECIFICATION.md#58-testing-intelligence) | Testing intelligence | C29 |
| [59](MASTER_SPECIFICATION.md#59-definition-of-done) | Definition of Done | C30, E34 |
| [60](MASTER_SPECIFICATION.md#60-feature-lifecycle) | Feature lifecycle | C30, C31, E27 |
| [61](MASTER_SPECIFICATION.md#61-architecture-decision-records) | Architecture decision records | C06 |
| [62](MASTER_SPECIFICATION.md#62-security-and-privacy) | Security and privacy | C25, C32 |
| [63](MASTER_SPECIFICATION.md#63-performance-intelligence) | Performance intelligence | C33, E13 |
| [64](MASTER_SPECIFICATION.md#64-project-health-and-technical-debt) | Project health and technical debt | C34 |
| [65](MASTER_SPECIFICATION.md#65-safe-refactoring) | Safe refactoring | C17, C35 |
| [66](MASTER_SPECIFICATION.md#66-git-and-change-management) | Git and change management | C36 |
| [67](MASTER_SPECIFICATION.md#67-flutter-sdk-upgrade) | Flutter SDK upgrade | C37 |
| [68](MASTER_SPECIFICATION.md#68-release-intelligence) | Release intelligence | C38 |
| [69](MASTER_SPECIFICATION.md#69-sdk-upgrade-modes) | SDK upgrade modes | C39, C40 |
| [70](MASTER_SPECIFICATION.md#70-migration-execution-workflow) | Migration execution workflow | C37, C40, C43 |
| [71](MASTER_SPECIFICATION.md#71-code-modernization) | Code modernization | C39 |
| [72](MASTER_SPECIFICATION.md#72-dependency-upgrades) | Dependency upgrades | C41 |
| [73](MASTER_SPECIFICATION.md#73-native-platform-migration) | Native platform migration | C42 |
| [74](MASTER_SPECIFICATION.md#74-architecture-and-ecosystem-migration) | Architecture and ecosystem migration | C07, C44 |
| [75](MASTER_SPECIFICATION.md#75-migration-safety-and-recovery) | Migration safety and recovery | C43 |
| [76](MASTER_SPECIFICATION.md#76-service-and-integration-generators) | Service and integration generators | C46 |
| [77](MASTER_SPECIFICATION.md#77-project-bootstrap) | Project bootstrap | C45 |
| [78](MASTER_SPECIFICATION.md#78-cicd-and-release-automation) | CI/CD and release automation | C47, C48 |
| [79](MASTER_SPECIFICATION.md#79-custom-workflow-engine) | Custom workflow engine | C24, C50, E26 |
| [80](MASTER_SPECIFICATION.md#80-devkit-mcp-server) | DevKit MCP server | C27 |
| [81](MASTER_SPECIFICATION.md#81-plugin-and-extension-sdk) | Plugin and extension SDK | C27, C49, C51 |
| [82](MASTER_SPECIFICATION.md#82-profile-sharing-and-community) | Profile sharing and community | C49, C52, C53 |
| [83](MASTER_SPECIFICATION.md#83-private-readwrite-reference-profile-conditional-on-real-source) | Private Read/Write reference profile (conditional on real source) | Cross-cutting |
| [84](MASTER_SPECIFICATION.md#84-private-design-system-skill) | Private design system skill | Cross-cutting |
| [85](MASTER_SPECIFICATION.md#85-sdk-migration-skill) | SDK Migration Skill | C44 |
| [86](MASTER_SPECIFICATION.md#86-configuration-and-versioning) | Configuration and versioning | C01, C02, C07, C10, C44 |
| [87](MASTER_SPECIFICATION.md#87-sources-of-truth-and-conflicts) | Sources of truth and conflicts | C06 |
| [88](MASTER_SPECIFICATION.md#88-file-safety-and-transactions) | File safety and transactions | C25, C32, C35, C36, C43, E20, E30 |
| [89](MASTER_SPECIFICATION.md#89-cross-platform-requirements) | Cross-platform requirements | C01, C47 |
| [90](MASTER_SPECIFICATION.md#90-mandatory-end-to-end-experiences) | Mandatory end-to-end experiences | C16, C29, C36, C45, E08, E11, E21, E24, E25, E28, E30, E32, E35 |
| [91](MASTER_SPECIFICATION.md#91-test-strategy-for-devkit) | Test strategy for DevKit | C29 |
| [92](MASTER_SPECIFICATION.md#92-architecture-independence-acceptance) | Architecture independence acceptance | C02, C05, E35 |
| [93](MASTER_SPECIFICATION.md#93-canonical-capability-register) | Canonical capability register | Cross-cutting |
| [94](MASTER_SPECIFICATION.md#94-dependency-aware-implementation-roadmap) | Dependency-aware implementation roadmap | C53 |
| [95](MASTER_SPECIFICATION.md#95-documentation) | Documentation | Cross-cutting |
| [96](MASTER_SPECIFICATION.md#96-package-distribution) | Package distribution | C48 |
| [97](MASTER_SPECIFICATION.md#97-github-repository-and-publication) | GitHub repository and publication | C48 |
| [98](MASTER_SPECIFICATION.md#98-final-verification) | Final verification | C48, E34 |
| [99](MASTER_SPECIFICATION.md#99-final-delivery-report) | Final delivery report | Cross-cutting |
| [100](MASTER_SPECIFICATION.md#100-final-execution-instructions) | Final execution instructions | Cross-cutting |

Appendices A–D govern repository continuity, coordination, recovery and cloud publication boundaries. Scenario acceptance is indexed under §90 with actual evidence in the verification report.

See the [end-to-end scenario matrix](reports/SCENARIO_MATRIX.md) for individual coverage and open acceptance requirements for scenarios A–L.

## Scoped requirement evidence

| ID | Specification | Source and verification |
| --- | --- | --- |
| C11.5 | §18 | `api_models.dart`, `api_models_test.dart` and `api_model_cli_test.dart` exercise strict nested DTO field codecs. |
| C11.6 | §§18–19, 92 | T-012d verifies runtime dependency declarations for listing, decision links and rendering, including shadowed built-ins, development-only declarations and overrides. Existing generation, binding, template and Flutter tests establish partial C11.1–4 coverage. |
| E02.3 | §§19–20 | T-002t checks exact effective project and pinned generator metadata. T-003m, T-012d and core_bindings tests provide partial E02.1–2 evidence. |
| E02.4 | §§19–20 | T-002u verifies template and static path patterns, required packages, declared variables and public bindings. Tests distinguish invalid definitions and missing evidence. |
| E02.5 | §§19–20, 88 | T-002v adds portable generator creation. CLI round trip, dry-run parity, safe output and refusal verified. |
| E02.6 | §§19 and 88 | T-002w verifies guarded project import on Linux with no implicit dependency installation or override. All four CI jobs passed at 8b953fa. Broader lifecycle remains open. |
| E02.7 | §§19, 90 G | T-002ac verified selection by supplied and defaulted inputs, stale review refusal, path safety, redacted metadata and execution of both receipt types. |
| E02.8 | §§19–20 | T-002ad checks exact template versions, raw file and inline content digests, inspection, validation, make, reviewed generator import, profile import and catalog reload. |
| E02.9 | §19 | T-002ae verifies compatible_profiles and required_platforms across portable definitions, project and installed catalog entries, list, inspect, validate, logical references and make. Directory presence does not verify a build. |
| E02.10 | §§13, 19 | T-002af reuses the effective rule registry for exact pre-checks and validates missing, malformed, failed, pending and passing rules. Generation reports only rule ID and status. |
| E02.11 | §§13, 19, 20, 88 | T-002ag checks staged naming, imports and paths through effective validators with pending evidence and failed checks blocking generation. The project and its journal remain unchanged on refusal. |
| E02.12 | §19 | T-002ah verifies read feature, read properties, model user, list as both a reserved type and an ordinary name, duplicate arguments and conflicting draft selectors. |
| E02.13 | §§20, 62 | T-002ak uses one generation.dart source reader for validation and rendering. generation_test.dart and template_cli_test.dart cover byte boundaries, path case, changed encoding and no writes. |
| E02.14 | §§20, 62 | T-002al and ADR-011 cover MasonSource, generator metadata, inspection, validation, creation, registration and make. See mason_source_test.dart and mason_generator_cli_test.dart for nested conditions, literals, forbidden syntax, pins and portability. |
| E02.15 | §§20, 88 | T-002am guards reviewed staging before journal creation. make_plan_cli_test.dart and feature_spec_cli_test.dart verify stale scope and draft refusal. flutter_smoke.dart checks approved output digests. |
| E02.2, C11.4 | §§20, 62, 88 | T-002an verifies profile import, catalog reload, exact pins, project override precedence, refused hooks, golden output and preservation of edited journaled files in mason_generator_cli_test.dart. T-002ao verified E02.2 at e56ff36 with a globally activated project generator, package imports, conditional rendering, a journaled receipt and a running consumer. Native and Flutter matrices passed at 7175db5 and f2f6222. |
| E02.1, C11.3 | §§19, 90 G | T-002ai covers the literal configuration with generator_examples_cli_test.dart and flutter_smoke.dart --custom-only. Both examples preview and generate at the expected paths. T-002aj verifies §90 G with a reviewed portable pin and the generated receipt reused through both role selectors. Together with E02.3–.12 and the grammar, conditional and compatibility CLI tests this verifies §19 on Linux. §20 remains partial. |
| E01.3 | §§18, 92 | T-002x exercises Cubit, Bloc, provider and notifier through two package-specific profile definitions with actual generated Flutter behavior, dependency and conflict gates. |
| E01.4 | §18 | T-002y exercises an explicitly selected interceptor profile with a real package:http client. The minimal CLI has no HTTP client dependency requirement. |
| E01.1, C11.2 | §18 | T-002z verified 21 built-ins plus five explicit profile types. Each preview matched its generated file and each duplicate failed without changing project bytes. Generated imports resolved. Four added tests use every minimal library. The test scaffold is intentionally skipped until customized. |
| E01.2, E35.2 | §54 | T-002aa verifies a guarded minimal starter, token test, manual wiring guide, English source and real Arabic target. T-002z covers basic generators and the existing OpenAPI list and form gates exercise loading, empty, failure, retry and submission. |
| E01 | §§18, 54 | T-002ab reconciled E01.1–4 with [the closure audit](CAPABILITY_CLOSURE_AUDIT.md#e01-closure-decision). Native Dart and Flutter Web passed at 2e8def5 and the Linux profile regression passed at f32f891. |
| C16.5 | §28 | `api_models.dart` and the T-004d and T-004e Dart codec tests verify typed selected component generation. |
| C16.6 | §28 | `api_models.dart`, `json_pointer.dart` and the T-004e service and CLI tests verify scoped reference resolution and rejection before writing. |
| C16.7 | §28 | Bounded read-only Swagger 2 operation inspection verifies exact source bytes, effective parameter identity and override, explicit unresolved references and malformed input refusal. |
| C16.8 | §§28, 88 | Create-only Swagger 2 import preserves source SHA-256 and stores a minimized, bounded contract projection. Offline replay retains concordant operation evidence and reports unresolved cases. |
| C16.9 | §28 | Swagger 2 operation inventory resolves bounded local reusable responses on inspection and replay. Tests verify escaped identities and missing, external, malformed, cyclic and over-limit targets. |
| C16.10 | §28 | Read-only Swagger 2 inventory comparison binds both captured sources and reports observed declaration changes, potential impact, incomplete evidence and pending schema compatibility. |
| C16.11 | §§28, 62 | Bounded Postman v2.1 collection inspection reports exact raw provenance and declared request metadata. Tests verify redaction, incomplete evidence, no writes and no requests to fixture endpoints. |
| C16.12 | §§28, 62, 88 | Protected Postman v2.1 import stores exact capture provenance and bounded request evidence. Tests verify create-only behavior, offline replay without the source and refusal of unsafe stored projections. |
| C16.13 | §§28, 62 | Bounded JSON example inspection verifies exact source provenance, observed field and null counts, explicit schema uncertainty, duplicate refusal and withheld sample values. |
| C16.14 | §§28, 62, 88 | Protected create-only JSON example import stores structure and source SHA-256 without the sample values. Offline replay validates counts and keeps example authority independent of declared contracts. |
| C16.15 | §28 | Explicit OpenAPI draft preflight verifies exact source bytes, operation identities, effective parameters and path binding. Missing, unmatched and unresolved declarations stay explicit without writes. |
| C16.16 | §28 | Bounded OpenAPI draft reference observation verifies local target counts and retains dynamic, external and over-limit cases without exposing reference text or treating literal examples as references. |
| C16.17 | §28 | Read-only stored API validation verifies exact normalized record hashes, retained Swagger and Postman capture provenance and distinct JSON example authority. |
| C16.18 | §28 | OpenAPI draft and stored validation report bounded media declarations, local reusable owners, multipart, and explicit malformed, unresolved and over-limit content evidence. |
| C16.19 | §28 | Swagger 2 operation media evidence verifies document defaults, operation inheritance and overrides, explicit empty declarations, bounded replay and compatible legacy shape. |
| C16.20 | §§28, 62 | OpenAPI security preflight verifies bounded inheritance, operation overrides, local scheme resolution and anonymous declarations. Missing and unsupported schemes remain partial with credentials and enforcement outside observed evidence. |
| C16.21 | §§28, 62 | Swagger 2 security declaration capture verifies inherited and overridden alternatives, redacted metadata, unresolved schemes and legacy replay. |
| C16.22 | §28 | Read-only Postman comparison binds both source digests, reports matching relative signatures and one-sided declarations, and retains duplicates, incomplete requests and unverified API schema compatibility. |
| C16.23 | §28 | Scoped manual API inspection verifies exact declared operations and source bytes, bounded parameter and media observations, declared response statuses, duplicate refusal and explicit unknowns. |
| C16.24 | §28 | Guarded manual catalog import verifies dry-run, create-only and protected destinations. Offline validation and operations replay preserve original and stored provenance, withheld media parameters and explicit unknowns. |
| C16.25 | §28 | Exact manual capture comparison verifies authored ID matching, route and metadata changes, declaration gaps, rejected mixed formats and unverified schema compatibility. |
| C16.26 | §28 | Bounded OpenAPI 3.0 and 3.1 preflight and stored replay verify root payload types, type-level nullability, local success and error schemas, and unresolved or untyped shape diagnostics. |
| C16.27 | §28 | OpenAPI payload evidence verifies immediate property requiredness, array item types, enum counts, withheld labels and literals, and the shared detail budget. |
| C16.28 | §28 | Bounded nested OpenAPI payload evidence verifies shared local declarations, object and array traversal, recursive and dynamic gaps and explicit depth limits. |
| C16.29 | §28 | OpenAPI comparison verifies scoped request and response media and root type changes, nullable declarations, duplicate media ambiguity and incomplete coverage. |
| C16.30 | §28 | All supported API comparison formats verify exact stored record paths and hashes, distinct original provenance when captured, and read-only offline comparisons. |
| C16.31 | §28 | OpenAPI payload comparison verifies nested property and array-item coordinates, one-sided declared properties, requiredness changes and unresolved property evidence. |
| C16.32 | §28 | OpenAPI comparison verifies directional review findings from known root types, type-level nullability and property requiredness, with explicit uncertainty for full schema compatibility. |
| C16.33 | §28 | OpenAPI security comparison verifies effective declaration origin, explicit anonymous alternatives, reordered alternatives, minimized scheme observations and partial evidence with enforcement unverified. |
| C16.34 | §28, §90 | Versioned OpenAPI import verifies the original digest, protected create-only storage, legacy replay, and generated Flutter behavior. |
| C16.35 | §28 | OpenAPI draft and catalog evidence verify exact API version labels, missing or partial declarations, and comparison of known labels. |
| C16.36 | §28 | Swagger inspection and inventory replay verify bounded API version labels, comparison of known labels and explicit unavailable legacy evidence. |
| C16.37 | §28 | OpenAPI validation and diff verify request body requiredness, local reuse, optional defaults and invalid or unresolved evidence. |
| C16.38 | §28 | OpenAPI comparison verifies effective inherited parameter changes, operation overrides, unresolved identity handling and bounded coverage. |
| C16.39 | §28 | Directional OpenAPI comparison verifies new known input requirements and suppresses findings for unresolved inputs and reverse comparisons. |
| C16.40 | §28 | OpenAPI validation verifies effective parameter schema inheritance, operation overrides, locally referenced shapes and unresolved evidence. |
| C16.41 | §28 | OpenAPI validation verifies bounded parameter content media and types, withheld metadata and incomplete evidence for mixed or multiple declarations. |
| C16.42 | §28 | OpenAPI parameter schema comparison verifies matched root types, type-level nullability, media changes and unresolved schemas. |
| C16.43 | §28 | OpenAPI comparison verifies directional type findings, numeric containment, media changes and unresolved evidence. |
| C16.44 | §28 | OpenAPI validation verifies explicit pagination modes, inherited query identities and incomplete or malformed declarations. |
| C16.45 | §28 | OpenAPI comparison verifies pagination mode and query name changes, added or removed declarations, and missing effective query bindings. |
| C16.46 | §28 | OpenAPI validation verifies selected cursor continuation response properties and type-level nullability with unresolved evidence explicit. |
| C16.47 | §28 | OpenAPI comparison verifies changed continuation response declarations and missing bound properties without inferring runtime behavior. |
| C21.5 | §38 | Mock generation verifies bounded nested required fields, deterministic row variation, safe refusals and unchanged flat output. |
| C21.6 | §38 | Synthetic nullable fixtures verify required fields, nested repetition, stable nonnullable values and unsupported-schema refusal. |
| C21.7 | §38 | Standalone synthetic error fixtures verify exact source provenance, known constraints, deterministic output and safe invalid input handling. |
| C21.8 | §38 | Stored OpenAPI error fixtures verify explicit operation, status and media selection with exact catalog and original source provenance. |
| C21.9 | §38 | Stored OpenAPI error fixtures verify bounded nested local references for required properties and array items, with recursive, missing and external reference refusal. |
| C21.10 | §38 | Selected stored OpenAPI success fixtures verify concrete 2xx status, bounded object-list rows, reusable item schemas and exact source provenance. |
| C21.11 | §38 | Selected stored OpenAPI pagination fixtures verify page and offset declarations, bounded explicit row counts, exact provenance and offline behavior. |
| C21.12 | §38 | Standalone boundary fixtures verify declared object-list counts and inclusive numeric extremes with stable sibling values and exact schema provenance. |
| C21.13 | §38 | Selected standalone string boundaries verify bounded declared lengths, stable siblings, withheld example literals and exact schema provenance. |
| C21.14 | §§37/49 | Isolated real Flutter list preview verifies exact OpenAPI provenance, no-AI generation, synthetic interaction, guarded publication and production integrity. |
| C21.15 | §37 | Flutter list preview verifies independent appearance and direction across 320 and 1,280 logical-pixel viewports. |
| C21.16 | §§37/38 | Isolated Flutter form preview verifies selected request provenance, required and range validation, simulated submission and recovery. |
| C21.17 | §38 | Stored cursor fixtures verify explicit continuation binding, required object lists, scoped row counts, deterministic replay and exact source provenance. |
| C21.18 | §38 | Selected stored cursor fixtures verify explicit declared-null continuation, stable seeded rows, exact source provenance and refusal of nonnullable declarations. |
| C21.19 | §§37/38 | Flutter list preview verifies refresh progress, retained synthetic rows, sanitized failure, retry and stale completion handling. |
| C21.2 | §38 | Verified seeded fixture scenarios, isolated refresh and form validation, unknown assumptions, and exact local source provenance. See [the fixture acceptance audit](CAPABILITY_CLOSURE_AUDIT.md#c212-fixture-acceptance). |
| C21.20 | §38 | Standalone optional omission verifies declared requiredness, withheld defaults and examples, deterministic required fields and exact capture provenance. |
| C21.21 | §38 | Generate deterministic numeric and boolean fixtures from bounded enums subject to declared types and numeric limits. |
| C21.22 | §38 | Generate deterministic string fixtures from authorized schema enums subject to declared lengths and credential filtering. |
| C21.23 | §38 | Generate fixtures from explicit single-scalar nullable OpenAPI 3.1 type unions with bounded enum intersection and exact source evidence. |
| C21.24 | §38 | Generate explicit null for supported standalone scalar enums when the schema admits null and no bounded nonnull witness is available. |
| C21.25 | §38 | Generate an explicit null-only cursor continuation from a selected stored response while preserving bounded seeded rows and exact provenance. |
| C21.26 | §37 | Verify independent light and dark appearance and LTR and RTL direction at narrow and desktop widths while retaining entered form values. |
| C21.27 | §38 | Preview bounded schema-declared string choices using ordinal synthetic labels, with original values and defaults withheld. |
| C21.28 | §37 | Verify keyboard traversal and activation in the isolated Flutter list and form previews. |
| C21.29 | §38 | Associate a stored synthetic fixture with a caller-selected active feature and report exact feature and contract fingerprints. |
| C21.30 | §38 | Generate an explicitly selected stored success fixture as an empty object or list when the captured schema permits it. |
| C21.31 | §38 | Generate nullable fixtures from explicitly selected stored response schemas with dialect-specific declarations, local references and enum constraints. |
| C21.32 | §38 | Generate declared numeric, string and root array boundary fixtures from exact stored success responses with local references. |
| C21.33 | §38 | Generate a seeded stored success fixture with an explicitly selected optional property omitted while preserving required fields and exact provenance. |
| C23.5 | §42 | `ai_capabilities.dart` and `ai_capabilities_test.dart` verify strict versioned reports and execution-kind boundaries. |
| E22.3 | §50 | `ai_capabilities.dart`, `cli.dart`, and the T-007b report and foundation tests verify readiness, offline policy and read-only inventory output. |
| C37.3 | §67 | `maintenance.dart` and `maintenance_test.dart` verify target ranges and provenance. The T-008e report records the actual Flutter target from a detached checkout. |
| C41.2 | §72 | `maintenance.dart` and the isolated T-008e dependency rehearsal compare declared constraints with actual solver evidence. |
| C42.2 | §73 | `android_upgrade_assessment.dart`, `android_upgrade_assessment_test.dart` and real offline T-008f CLI evidence cover static Android Gradle metadata for Flutter 3.50.1. |
| C03.5 | §12 | `guidance.dart`, `guidance_test.dart` and `cli_workflow_test.dart` verify opt-in path inventory, enumeration bounds, symlink exclusion and metadata-only defaults. |
| C03.6 | §12 | `guidance.dart`, `guidance_test.dart` and `cli_workflow_test.dart` verify exact local comparison, binary files, changed instructions and partial behavior. |
| C03.7 | §12 | `guidance.dart`, `changes.dart` and `skill_add_cli_test.dart` verify exact local bundle capture, protection, binary writes and discovery. |
| C03.8 | §86 | `guidance.dart`, `semantic_version.dart`, `skill_add_cli_test.dart` and existing profile regressions verify exact managed skill identities and version selection. |
| C03.9 | §12 | `guidance.dart`, `guidance_test.dart` and `skill_versions_cli_test.dart` verify bounded managed inventory, selection evidence and exact validation. |
| C03.10 | §12 | `guidance.dart`, `cli.dart` and `skill_sync_cli_test.dart` verify exact local sync, byte conflicts and unchanged active selection. |
| C06.5 | §61 | `handoff.dart`, `cli.dart` and `feature_plan_cli_test.dart` verify effective feature decisions in read-only plans, with pending steps and provenance. |
| C06.6 | §§61, 87 | `decisions.dart`, `features.dart` and `decision_cli_test.dart` verify exact local feature and related ADR link resolution, partial diagnostics and read-only behavior. |
| C06.7 | §§61, 87 | `decisions.dart`, `guidance.dart` and `decision_cli_test.dart` verify exact effective rule lookups, local overrides, malformed records, partial evidence and metadata-only output. |
| C06.8 | §§12, 61, 87 | `decisions.dart`, `guidance.dart` and `decision_cli_test.dart` verify active skill selection, exact manifest paths, stale and unsafe targets and metadata-only evidence. |
| C06.9 | §§19, 20, 61, 87 | `decisions.dart`, `generation.dart` and `decision_cli_test.dart` verify only exact configured template file paths and expose metadata without opening or rendering the files. |
| C12.3 | §§19, 20 | `generation.dart`, `cli.dart` and `template_cli_test.dart` cover effective template source inventory, exact file evidence, precedence, partial output and no writes. |
| C12.4 | §§19, 20, 62 | `generation.dart`, `cli.dart` and `template_cli_test.dart` cover exact metadata inspection, bounded source access, UTF-8 and placeholder diagnostics without rendering or producing files. |
| C10.1 | §23 | T-003ax closes versioned local feature storage and consuming CLI paths. Populated typed evidence persists across reviewed replacement and resume, and a scaffold generated from the active v12 record renders in Flutter. |
| C10.2 | §86 | T-003ax verifies the feature schema lifecycle through explicit legacy migration, recorded unknowns, a digest-reviewed replacement and exact recovery on the native matrix. |
| C10.3 | §§23, 86 | `features.dart`, `cli.dart` and `feature_spec_cli_test.dart` cover read-only schema validation, exact catalog identity, bounded input and metadata-only output. |
| C10.4 | §§23, 26, 53, 86 | `features.dart`, `handoff.dart`, `feature_spec_cli_test.dart`, `handoff_test.dart` and `mcp_cli_test.dart` verify schema compatibility, recorded provenance, explicit unknowns and bounded portable output. |
| C10.5 | §§23, 86, 88 | `features.dart`, `cli.dart` and `feature_spec_cli_test.dart` verify explicit migration candidates, preservation, dry-run hash parity, candidate validation and guarded writes. |
| C10.6 | §§23, 87 | `handoff.dart`, `cli.dart` and `feature_plan_cli_test.dart` verify profile comparisons, pending review, legacy compatibility and budgeted output. |
| C10.7 | §§23, 62, 88 | `project.dart`, `features.dart` and `feature_spec_cli_test.dart` verify aggregate YAML text limits, normalized output limits, redaction and refusal before writes. |
| C10.8 | §§23, 26, 53 | Schema v3 validates typed navigation and permissions, reports metadata-only status, and carries scoped requirements and pending review into plans and bounded portable context. |
| C10.9 | §§23, 86, 88 | Explicit migration creates a separate v3 candidate from v1 or v2 with unknown new sections. Tests preserve source bytes, known v2 provenance and existing migration behavior. |
| C10.10 | §§23, 86, 88 | Read-only active edit preview binds explicit candidate and exact stored identity, reports raw digests and changed field names, and honors effective protections. |
| C10.11 | §§23, 86, 88, 89 | Linux compiled CLI and regression tests verify reviewed active replacement, exact candidate bytes, protected recovery storage, stale approval refusal, competing writers and reversible application. The Linux, macOS and Windows jobs and Flutter fallback passed. |
| C10.12 | §23 | Persist versioned stored OpenAPI binding intent with explicit unknown states and retain it in feature planning and bounded portable exports. |
| C10.13 | §86 | Explicitly migrate supported older feature records to create-only v4 candidates, preserving recorded navigation, permissions and profile provenance and initializing API bindings as unknown. |
| C10.14 | §23 | Generate an explicitly selected stored response fixture through recorded feature API binding intent, reporting exact feature and contract fingerprints. |
| C10.15 | §23 | Generate an isolated Flutter list or form preview through a selected recorded API binding with exact feature and schema evidence. |
| C10.16 | §23 | Retain typed business rules with explicit unknowns through feature validation, guarded edits, planning and portable export. |
| C10.17 | §86 | Explicitly migrate older feature drafts to create-only v5 candidates with prior API bindings and typed sections preserved and business rules initialized as unknown. |
| C10.18 | §23 | Build bounded read-only context from one exact active feature specification and its effective scoped decisions, retaining redacted typed evidence and both source and export fingerprints. |
| C10.19 | §23 | Render a deterministic portable implementation prompt from a bounded exact recorded feature and scoped decision context without invoking a provider. |
| C10.20 | §23 | Refresh scoped feature context in a bounded read-only resume report and compare the exact current source with a caller-provided prior fingerprint. |
| C10.21 | §23 | Generate a create-only feature scaffold from an exact project-local feature specification using the effective generator and reported source provenance. |
| C10.22 | §23 | Preserve typed related feature identities and explicit unknowns through validation, planning and portable context. |
| C10.23 | §86 | Explicitly migrate older feature drafts to create-only v6 candidates with earlier typed sections preserved and related features initialized as unknown. |
| C10.24 | §23 | Preserve typed test requirements and explicit unknowns through validation, planning and portable context, with execution pending. |
| C10.25 | §86 | Explicitly migrate older feature drafts to create-only v7 candidates with earlier typed sections preserved and test requirements initialized as unknown. |
| C10.26 | §23 | Preserve exact skill and rule version intent and explicit unknowns through validation, planning and portable context. |
| C10.27 | §86 | Explicitly migrate older feature drafts to create-only v8 candidates with earlier typed sections preserved and skill and rule versions initialized as unknown. |
| C10.28 | §23 | Preserve typed presentation layout and display field selections with explicit unknowns through validation, planning and portable context. |
| C10.29 | §86 | Explicitly migrate older feature drafts to create-only v9 candidates with earlier typed sections preserved and presentation initialized as unknown. |
| C10.30 | §§23, 34 | Apply explicitly selected active feature title and subtitle fields to a synthetic Flutter list preview after checking the exact stored response and display safety. |
| C10.31 | §23 | Preserve exact infrastructure role and Dart contract identities with explicit unknowns through feature validation, planning and portable context. |
| C10.32 | §86 | Explicitly migrate older feature drafts to create-only v10 candidates with earlier typed sections preserved and role bindings initialized as unknown. |
| C10.33 | §23 | Preserve typed pagination, cache and form requirements with explicit unknowns through feature validation, planning and portable context. |
| C10.34 | §86 | Explicitly migrate older feature drafts to create-only v11 candidates with earlier typed sections preserved and pagination, cache and form requirements initialized as unknown. |
| C10.35 | §23 | Preserve typed design and pending implementation requirements with explicit unknowns and keep private design links out of portable feature context. |
| C10.36 | §86 | Explicitly migrate older feature drafts to create-only v12 candidates with earlier typed sections and local design references preserved and new sections initialized as unknown. |
| C12.5 | §§20, 49, 62, 88 | `generation.dart`, `cli.dart` and `template_cli_test.dart` verify explicit literal extraction, protected and previewed writes, and golden generation through `make`. |
| C12.6 | §§12, 20, 49, 62, 88 | `guidance.dart`, `generation.dart`, `cli.dart` and `template_cli_test.dart` verify exact skill example selection, guarded extraction, and reproducible generation. |
| C12.7 | §§20, 49, 62 | T-003ay checks explicit selection and deterministic metadata-only source review with feature_template_sources.dart and template_feature_cli_test.dart. T-003s and T-003t already verify a guided fallback for single files and skill examples. Broader C12.1–2 remain partial. |
| C12.8 | §§20, 49, 62, 88 | T-003az covers exact exclusions, longest-match substitutions, changed sources, protection, zero-write refusals, journal receipts and regeneration in template_feature_publish_cli_test.dart. T-003bb verifies a competing second destination, incomplete transaction, changed-file preservation and non-destructive retry. |
| C12.9 | §§20, 49, 62 | T-003ba verified redacted refusal, destination and selector boundaries and generator-compatible placeholders in template_cli_test.dart and template_feature_publish_cli_test.dart. |
| C12.10 | §§20, 49, 88 | T-003bc verified approved extraction in template_cli_test.dart. Same-byte selector substitution, byte-order mark changes, stale scope, duplicate approvals and destination conflicts cannot create files. |
| C12.2 | §§20, 49 | T-003bd verified developer-guided fallback through offline no-AI reviewed creation, pinned registration, template validation and exact generation after source removal in template_cli_test.dart and a compiled consumer. File and feature goldens are covered by C12.5 and C12.8. |
| C12.1, C11.4 | §§20, 49, 62, 88 | T-003be verified template generation and extraction against the E02 engine matrix, T-003s–t and T-003ay–bd evidence, native CI and real Flutter fallback. See the C12 closure decision. |
| E06.3 | §§16–17 | T-003bf verified exact source selection over discovered declarations, part provenance, conjunction with the library URI and preserved public export checks in infrastructure_test.dart, core_bindings_test.dart and cli_workflow_test.dart. |
| E06.4 | §§16–17 | T-003bg verified failed part, owning unit and export library handling in infrastructure_test.dart and validation, dry-run, journaled refusal and recovery in template_cli_test.dart. |
| E06.5 | §§16–17 | T-003bh uses role_methods.dart for live and snapshot checks. infrastructure_test.dart covers identity and method kinds, core_snapshots_test.dart checks recorded evidence, and template_cli_test.dart verifies binding refusal and recovery. |
| E06.6 | §§16–17 | T-003bi verifies typed method shape requirements in infrastructure_test.dart, replay checks in core_snapshots_test.dart and refusal of previously reviewed generation after signature drift in template_cli_test.dart. |
| E06.7, C02.1 | §§11, 16–17, 62 | T-003bj verifies exact profile declarations, export, metadata-only diff, project remapping and rejection of malformed catalog records in profiles_test.dart. template_cli_test.dart verifies public role resolution and refusal outside project roots. |
| E06.1–2, C11.1 | §§11, 16–17, 90 B, 92 | T-003bk verifies exact declared contracts in Cubit and Riverpod with Flutter analysis and widget behavior. Reading Room rejects drift before writing. |
| E06.8 | §§16–17 | T-003bl verifies competing import diagnostics, explicit selection and no-write refusal in template_cli_test.dart and core_bindings_test.dart. core_snapshots_test.dart checks older records, diffs and invalid evidence. |
| E06.9 | §16 | T-003bp verifies exact static field types and instance field rejection before reviewed generation in template_cli_test.dart. profiles_test.dart checks pinning and independent overrides. core_snapshots_test.dart checks field evidence and tamper rejection. |
| E06.10 | §§16–17 | T-003br verifies variable kind and type across profile remap, snapshot replay and reviewed creation in profiles_test.dart, core_snapshots_test.dart and template_cli_test.dart. |
| E06.1 | §16 | T-003bu acceptance review in CAPABILITY_CLOSURE_AUDIT.md maps E06.3–10 and the independent real consumer gates. T-003bs checks the provider variable type without altering its name or the controller signature. |
| E06.2, E07.2–3 | §§16–17, 30, 34 | T-003bv resolves the exported Flutter Widget element and validates construction in shared_widget.dart. loading_role_cli_test.dart verifies refusal and no writes. The shared-list Flutter fixture verifies loading, failure, retry and data with a real public widget. |
| E06.2, E07.4–5 | §§16–17, 30, 34–35 | T-003bw covers simultaneous status roles, distinct imports, refusal and defaults in loading_role_cli_test.dart. The openapi shared_list_test Flutter fixture covers empty results, duplicate suppression, failure and successful retry. |
| E06.2, E07.6–7 | §§16–17, 34–35 | T-003bx verifies individual feedback defaults and refusal after constructor drift via loading_role_cli_test.dart. The real shared-list fixture checks list retry and form failure to success, private text exclusion and live-region widget ancestry. |
| E07.8–9 | §§16–17, 34–35 | T-003by uses supportsActionWidget, per-role class checks and the named callback adapter in contracts.dart. Mixed exports, nullable callback drift and real retry and submit interactions passed at e40c92e. |
| E06.11 | §§11, 16–17, 34–35, 62 | T-003bz adds api_widget_roles. Profile validation, import, override, diff and tamper checks are in profiles_test.dart. Verify CLI precedence in loading_role_cli_test.dart and the inventory Flutter fixture. |
| E06.12 | §§16–17, 34–35 | T-003cb shares WidgetRoleContracts across core validation and generation. The CLI suite checks consumer diagnostics, recovery, read-only operation and the no-default case. Flutter inventory verification pending. |
| E08.1, E08.5 | §§17, 29, 90 L | T-003bt verifies direct consumers of changed roles and edits to binding selections across snapshots in core_snapshots_test.dart and template_cli_test.dart. Wider consumer links and evidence invalidation remain open. |
| E08.6 | §§17, 25, 29, 62, 90 L | T-003ca captures configured list and form consumers at core index and resolved rebuild. core_snapshots_test.dart covers changed signatures, graph parity, missing evidence, remaps and invalid captures. loading_role_cli_test.dart exercises constructor drift, removal of the active pin and read-only comparison. |
| E06.1–2, E08.5 | §§16–17, 90 B and L | T-003bq tested isolated controller field drift on real Riverpod. T-003bu changed a single pinned method return type, traced direct generator impact, refused stale creation then executed the restored Dart consumer in cli_workflow_test.dart. |
| E06.1–2, C11.1 | §§16–17, 90 B, 92 | T-003bm verifies independent public provider resolution and rejection of withdrawn exports before both provider preview and reviewed panel creation. |
| E05.1–4 | §§15–17 | Discovery and snapshot evidence for declarations, role choices and changes in T-003bf–bl establishes partial section support. T-003bn verifies current contract inspection by name and qualified ID in cli_workflow_test.dart. Usage, fingerprints and full invalidation remain open. |
| E05.5 | §§15, 17 | T-003bo resolves type, constructor, function and top-level variable references by analyzer identity within configured sources. cli_workflow_test.dart verifies offsets, ambiguity, privacy, scope, read-only behavior and partial results. |
| C04.4 | §§13, 55 | `guidance.dart`, `cli.dart` and `rule_explain_cli_test.dart` verify exact rule explanation, effective profile overrides, scoped evidence and severity-sensitive exit behavior. |
| C04.5 | §§13, 62, 86, 88 | `rule_catalog.dart`, `cli.dart` and `rule_catalog_cli_test.dart` verify bounded exact rule version installation, create-only protection, preview parity and unchanged active configuration. |
| C04.6 | §§13, 62, 86, 89 | `rule_catalog.dart`, `cli.dart` and `rule_catalog_cli_test.dart` verify exact inspection, bounded inventory, hashed identity and redacted partial output. |
| C04.7 | §§13, 86, 87 | `profiles.dart`, `cli.dart` and `rule_catalog_cli_test.dart` verify exact selection, precedence, conflicts, repair and ADR link evidence. |
| C04.8 | §§13, 61, 87 | `rule_catalog.dart`, `cli.dart`, `decisions.dart` and `rule_catalog_cli_test.dart` verify exact active version and manifest path in rule and ADR reports. |
| C04.9 | §§13, 55, 62 | `guidance.dart`, `dart_directive_checks.dart` and `import_rule_cli_test.dart` verify direct and conditional import checks, scope and exceptions, incomplete evidence and local manifest integrations. |
| C04.10 | §§13, 55, 62 | `guidance.dart`, `dart_directive_checks.dart` and `import_rule_cli_test.dart` verify lexical URI prefix boundaries, combined selectors, conditional directives and shared declaration validation. |
| C04.11 | §§13, 55, 57, 66 | `maintenance.dart`, `guidance.dart` and `changed_validation_cli_test.dart` verify protected change evidence for nested project paths, rename sources, deletions and exceptions. |
| C04.12 | §§13, 55, 62 | `dart_directive_checks.dart`, `import_rule_cli_test.dart` and `changed_validation_cli_test.dart` verify lexical export boundaries and independent import behavior. |
| C04.13 | §§13, 55, 62 | `dart_inheritance_checks.dart`, `dart_source_checks.dart`, `inheritance_rule_cli_test.dart` and `changed_validation_cli_test.dart` verify scoped direct type names and lexical clause evidence. |
| C28.4 | §§55, 66 | `cli.dart` and `changed_validation_cli_test.dart` verify opt-in fast changed-only scope, independent required paths and unavailable or partial Git coverage. |
| C17.4 | §§25, 29, 66 | `dependency_impact.dart`, `maintenance.dart` and `dependency_git_impact_cli_test.dart` verify worktree path mapping, reverse imports, project scoping and coverage gaps. |
| C17.5 | §§25, 29, 58 | `dependency_impact.dart`, `dependency_impact_test.dart` and `dependency_git_impact_cli_test.dart` verify scoped test candidates, indexed coverage and relationship evidence. |
| C17.6 | §§25, 29 | `infrastructure.dart`, `dependency_graph.dart`, `dependency_graph_test.dart` and `dependency_git_impact_cli_test.dart` verify configured resolved library and part files independently of public symbols. |
| C17.7 | §§25, 29 | `infrastructure.dart`, `dependency_graph.dart`, `dependency_impact.dart` and scoped graph and Git CLI tests verify resolved exports and mixed-edge traversal. |
| C17.8 | §§25, 29, 62 | `infrastructure.dart` and the resolved analyzer and Git impact fixtures verify project-relative import identities, test impact and redaction. |
| C17.9 | §§25, 29, 62 | `infrastructure.dart`, `dependency_graph.dart` and `dependency_graph_test.dart` verify conditional declarations, scoped URI normalization and independence from active resolved edges. |
| C17.10 | §§29, 62, 66 | `maintenance.dart`, `cli.dart` and `dependency_committed_impact_cli_test.dart` verify exact committed path provenance, nested scope and worktree limitations. |
| C13.3 | §§25, 29, 62, 86 | `core_snapshots.dart`, `core_snapshots_test.dart` and `cli_workflow_test.dart` verify optional graph persistence, bounded read and create, digests and v1 compatibility. |
| C13.4 | §§25, 29, 66, 86 | `maintenance.dart`, `core_snapshots.dart` and the snapshot and Git CLI tests verify observed Git revision, cleanliness, exact digests and legacy snapshot compatibility. |
| C17.11 | §§29, 62, 66 | `cli.dart`, `dependency_impact.dart` and `dependency_committed_impact_cli_test.dart` verify exact clean base snapshots, scoped removed paths and independent historical reverse evidence. |
| C17.12 | §§25, 29 | `dependency_impact.dart`, `cli.dart` and `dependency_git_impact_cli_test.dart` verify exact current source membership, qualified identity, empty indexed coverage, and compatibility with the historical report. |
| C13.5 | §§25, 66 | `core_snapshots.dart`, `cli.dart`, `core_snapshots_test.dart` and `dependency_committed_impact_cli_test.dart` verify read-only current Git observations against captured provenance. |
| C13.6 | §§25, 29 | `core_snapshots.dart`, `core_snapshots_test.dart` and `cli_workflow_test.dart` verify stable graph deltas, coverage and compatibility with contract-only comparisons. |
| C13.7 | §§25, 62, 66 | `source_fingerprints.dart`, `cli.dart` and `dependency_git_impact_cli_test.dart` verify bounded current-byte fingerprints and removed Git paths. |
| C13.8 | §§25, 66 | `source_fingerprints.dart`, `cli.dart` and `dependency_git_impact_cli_test.dart` verify exact Git-visible dependency and configuration invalidation evidence independently of scoped Dart fingerprints. |
| C13.9 | §§25, 62 | `source_fingerprints.dart`, `cli.dart` and `cli_workflow_test.dart` verify initial bounded source inventory independent of Git, exact roots and path safety. |
| C13.10 | §§25, 62 | `source_snapshots.dart`, `cli.dart` and `cli_workflow_test.dart` verify bounded immutable source fingerprint records and guarded writes. |
| C13.11 | §§25, 29 | `source_snapshots.dart`, `cli.dart` and `cli_workflow_test.dart` verify exact digest comparison, complete membership changes and explicit partial coverage. |
| C13.12 | §§25, 66 | `source_snapshots.dart`, `cli.dart` and `dependency_git_impact_cli_test.dart` verify Git candidate comparison and unexamined-path exclusion. |
| C13.13 | §§25, 66 | `git_provenance.dart`, `source_snapshots.dart` and `dependency_git_impact_cli_test.dart` verify exact observed Git provenance in v2 source baselines and v1 compatibility. |
| C13.14 | §§25, 66 | `source_snapshots.dart`, `source_fingerprints.dart`, `cli.dart` and the real Git CLI fixture verify exact committed path comparison and independent current observations. |
| C13.15 | §§25, 66 | `source_snapshots.dart`, `cli.dart` and the real Git CLI fixture verify carried evidence, new hashes and blocked proposals. |
| C13.16 | §§25, 62, 66 | `source_snapshots.dart`, `cli.dart` and the real Git CLI fixture verify immutable eligible refresh storage, validation and exact evidence. |
| C13.17 | §§25, 62 | `project_inspection.dart`, `cli.dart` and `cli_workflow_test.dart` verify compact resolved counts and scoped coverage. |
| C13.18 | §§25, 62 | `project_inspection.dart`, `resolved_symbols.dart`, `cli.dart` and `cli_workflow_test.dart` verify exact compact public symbol and class evidence and independent analysis coverage. |
| C13.19 | §§25, 62 | `features.dart`, `cli.dart` and `cli_workflow_test.dart` verify exact feature metadata, scoped disambiguation and bounded partial catalog evidence. |
| C13.20 | §§25, 62, 66 | `cli.dart`, `core_snapshots.dart` and `cli_workflow_test.dart` verify configured rebuild, guarded core graph snapshot parity and existing CLI behavior. |
| C13.21 | §§25, 62 | T-005ae implemented exact compact captured declaration evidence in the snapshot and CLI services. The captured inspection CLI tests verify provenance, scope, sanitized malformed data, and legacy behavior. |
| C13.22 | §§25, 62 | T-005af persists normalized scoped declarations in v2 graph captures. The captured conditional CLI tests verify legacy availability, dry-run parity, historical reads and redaction. |
| C13.23 | §§25, 62 | T-005ag compares conditional declaration shapes in `core_snapshots.dart`. Service and CLI tests cover shape changes, duplicate counts, line movement and evidence availability. |
| C13.24 | §§25, 62 | T-005ah adds exact compact file inspection in `project_inspection.dart`, `core_snapshots.dart` and the CLI. File inspection tests cover part and declaration-free membership, scoped missing and partial cases, safe path rejection and read-only historical lookup. |
| C13.25 | §§25, 29, 62 | T-005ai adds a persisted-evidence refresh plan in `resolved_refresh_plan.dart`, reused graph traversal and the normal CLI. Tests verify exact input compatibility, known dependency candidates, incomplete coverage and read-only historical operation. |
| C13.26 | §§25, 29, 62 | T-005aj adds scoped analyzer discovery and guarded reanalysis through `infrastructure.dart`, `resolved_refresh_plan.dart` and the CLI. Service and CLI tests verify selected paths, findings and worktree and fingerprint guards. |
| C13.27 | §§25, 29, 62 | T-005ak adds an incremental graph preview to the resolved refresh service. The real Git CLI fixture verifies parity with a full rebuild, conditional and removed evidence, legacy gaps, carried drift and identity conflicts. |
| C13.28 | §§25, 29, 62 | T-005al persists and inspects exact graph refresh records in `resolved_graph_snapshots.dart`. The real CLI fixture verifies dry-run digests, guarded and immutable writes, invalid data refusal and independence from current configuration. |
| C13.29 | §§25, 62 | T-005am verifies scoped fingerprints, Git revision and analyzer membership around capture. Unit and compiled Git tests cover baseline provenance, refusal on drift, legacy compatibility and use in refresh planning. |
| C13.30 | §§25, 29, 62 | T-005an checks historical graph and baseline compatibility in `resolved_graph_snapshots.dart` and the CLI. Tests cover matching real revisions, mismatched paths and bytes, wrong revision, and changed referenced refresh bytes. |
| C13.31 | §§25, 29, 62 | T-005ao adds explicit saved incremental base selection to the plan and CLI. The three-commit Git fixture checks exact previous provenance, affected consumers, digest refusal and historical operation. |
| C13.32 | §§25, 29, 62 | T-005ap adds chained preview and save through the normal CLI and versioned graph storage. Tests verify exact immediate ancestry, active graph parity, carried evidence, historical reads and invalid input refusal. |
| C13.33 | §§25, 29, 62 | T-005aq adds eligible observed sources to normal scoped reanalysis and graph persistence. The real Git test verifies added libraries and parts, retired paths, rebuild parity and blocked writes for incomplete analysis. |
| C13.34 | §§25, 29, 62 | T-005ar verifies bounded live graph refresh membership through the existing source inventory. Compiled CLI tests cover ignored additions, unsafe entries, unchanged selected-only behavior and blocked writes. |
| C13.35 | §§25, 29, 62 | T-005as captures exact known analyzer inputs before and after a bound rebuild, refuses unavailable or changed inputs, and preserves validated historical evidence. |
| C13.36 | §§25, 29, 62 | T-005at verifies the captured inputs around scoped analysis and again before saving. Derived records retain matching observations through chained refreshes. |
| C13.37 | §§25, 29, 62 | T-005au compares historical core or incremental graph analyzer inputs with bounded live observations. Git cleanliness and input differences remain independent, and historical-only reads stay available. |
| C13.38 | §§25, 29, 62 | T-005av preserves local include relationships and exact bytes through saved graph evidence. Bound rebuilds reject missing inputs and historical comparisons identify indirect drift even at a clean Git revision. |
| C01.6 | §§9, 10, 89 | T-001f reports bounded SDK cache and FVM pin evidence through doctor and reuses it for upgrade planning. The compiled CLI fixture verifies no Flutter invocation. |
| C01.7 | §§9, 10, 62, 89 | T-001g observes package identity, platform directories, infrastructure candidates and cached SDK evidence before confirmation. Init remains create-only and suggestions never select paths. |
| C32.7 | §§9, 62 | T-001h redacts recognized configuration fields, credential shapes and links in human and machine output. Environment references remain visible and validation still uses effective source data. |
| C01.8 | §§9, 89 | T-001i verifies quiet human summaries, operation-correlated verbose stderr, ANSI controls, JSON results and MCP protocol separation. |
| C01.9 | §§9, 10, 89 | T-001j returns exit 130 for terminal EOF before a confirmed selection and creates no configuration. Normal Enter and unattended modes remain verified. |
| C01.10 | §§9, 89 | T-001k closes the Git stdin and cancels owned output streams on timeout. An isolated POSIX caller exits despite inherited handles held by a fixture child. |
| C01.11 | §§9, 62, 86, 89 | T-001l validates a bounded explicit local candidate and exact profile and rule references without requiring or changing the active configuration. |
| C01.12 | §§9, 62, 86, 88 | T-001m previews a validated replacement from exact local bytes, honors current effective protections and leaves both files intact. |
| C01.13 | §§9, 62, 86, 88, 89 | Partial. T-001na verifies Linux reviewed apply, owner/group/mode, private recovery, lock contention and process interruption. T-001nb verifies macOS apply. T-001nc1 and T-001nc2 passed Windows runner checks for native file identity and protected recovery ACLs. T-001nc3 passed the scoped Windows NTFS configuration apply suite and the broader b5f8ff4 matrix. macOS rejects ACLs and BSD flags. Other Windows filesystems and permission metadata outside owner, group and DACL remain outside the verified implementation. |
| C01.13 regression | §§9, 62, 88, 89 | T-001nb1 checks read-only mode and macOS ACL refusal with extra metadata, plus private storage refusal before artifacts appear. The macOS cases and the full matrix passed. |
| C01.14 | §§9, 89 | T-001o adds terminal stderr activity for slow asynchronous dispatch and verifies clean JSON, noninteractive, quiet, prompt and redirected streams in Linux. |
| C01.15 | §§9, 88 | T-001p distinguishes missing approval from malformed, incomplete or stale review evidence and verifies no writes. |
| C01.16 | §10 | T-001q reports bounded explicit workspace member manifests and the selected package’s resolution declaration. T-001r verifies bounded immediate-child patterns. Other patterns and ancestor lookup remain open. |
| C01.17 | §10 | T-001s observes fixed resource locations using scoped entry types, with no manifest loading or configuration adoption. |
| C01.18 | §10 | T-001t checks the selected manifest’s Dart SDK constraint against the running runtime and reports advisory compatibility with no tooling changes. |
| C01.19 | §§10, 11 | T-001u observes bounded verified catalog identities and preserves default and explicitly pinned selections. |
| C02.5 | §§11, 86 | T-002k compares exact installed versions using validated manifests without loading or editing active configuration. |
| C02.6 | §§11, 86, 88 | T-002l previews an explicit local profile pin with effective generator, rule and protection evidence. T-002m implements reviewed apply and awaits macOS and Windows runner evidence. |
| C02.7 | §§11, 86, 88 | T-002m applies exact reviewed profile pins through native configuration transactions. The native configuration suite passed on Ubuntu, macOS and Windows at 31b1e8e. |
| C02.8 | §§11, 86 | T-002n previews semantic upgrades of an active exact installed profile and reports candidate and comparison evidence. |
| C02.9 | §§11, 86, 88 | T-002o applies an exact newer reviewed profile update through the configuration lock and retained original. The native configuration suite passed on Ubuntu, macOS and Windows at 31b1e8e. |
| C02.10 | §§11, 86 | T-002p validates optional Dart SDK constraints and reports compatibility in profile validation and selection. Profile diff reports changes to the field. |
| C02.11 | §§11, 86 | T-002q validates profile Flutter SDK constraints against bounded observed cache evidence and keeps unavailable versions explicit. |
| C06.10–C06.12 | §§61, 87 | T-003aa verifies logical template resolution. T-003ab and T-003ac cover canonical discrepancy planning and concurrent publication. |
| C06.11 | §§61, 87 | T-003ab reports canonical scoped link discrepancies in feature planning and requires review for recorded rejections, independent of portable export. |
| C06.12 | §§61, 87, 88, 89 | T-003ac implements cooperating locking and native create-only publication. Linux passed. The native suite passed on Linux, macOS and Windows at 2cfb617. |
| C02.12 | §§11, 86 | T-002r verifies local profile manifest creation, dry-run, protected destinations and separate exact catalog import. |
| C06.1–C06.12 | §§61, 87, 88, 89 | T-003ad reconciles lifecycle and provenance, related and scoped catalog links, applicable feature planning, explicit rejection review and concurrent create-only publication. All relevant native and regression checks passed. |
| C38.2–C38.5 | §68 | T-009a verifies explicit local host archives and read-only upgrade attachment. T-009b verifies bounded live acquisition and offline cache replay. T-009c1 verifies exact classified source findings in the reviewed Flutter/Dart range. T-009c2b verifies exact official note acquisition and replay. T-009e verifies broader C38.4 coverage with the package and native source evidence. T-009d1 covers reviewed Android native provenance and T-009d2 covers reviewed package provenance. |
| C38.6 | §68 | T-009c2a verifies live independent Dart archive listing, bounded pagination, original page digests, exact numeric range and offline CLI replay. |
| C38.7 | §68 | T-009c2b verifies exact official Flutter notes, Dart stable VERSION and pinned changelogs, source digests, explicit publisher labels and offline release matching. |
| C02.13 | §§11, 86 | T-002s verifies explicit exact export, deterministic digest, independent import, protected destinations and unchanged active selection. |
| C02.14 | §§11, 16–17, 90 B, 92 | T-012c generates a custom Flutter screen from an imported specification and installed Cubit profile. Tests verify public core reuse, rules, skill, receipt, removal, controller changes and pending review. E06.1–2 remain partial. |
| C02.15 | §§90 G, 92 | T-012d uses a Riverpod panel with independent path, naming, role binding and import validator. The final compiled replay verified shared state and isolated overrides at 8c7d769. T-012b–d supply partial E35.1–4 evidence. |
| C02.3, E35.4 | §§90 H, 92 | T-012e and T-012b–d demonstrate public minimal, Cubit and Riverpod collection apps with one CLI. Catalogs, dependencies, manifests, role imports, naming, rules, custom feature type, protected destinations and behavior are checked together. Optional private material was not used. |
| C38.8 | §§67, 68 | T-009d1 verifies five live Android checker captures, exact offline revision-bound replay, missing and mismatched captures, and read-only target declaration review. |
| C38.9 | §§67, 68 | T-009d2 verifies source digests and offline replay for exact reviewed design packages, range applicability, declared dependency constraints and unresolved alternate sources. |
| C38.10 | §68 | T-009e1 verifies broader exact Flutter and Dart rows, observed inventory-only releases, distinct missing sources and sections, unclassified or truncated content, and identical guidance in offline inspection and planning. |
| C22.3–C22.5 | §39 | T-006e verifies bounded existing Flutter ARB inventory, missing messages, precise decoded duplicate keys, unsafe catalog and inventory gaps, and unchanged translation bytes. |
| C38.11 | §68 | T-009e2 verifies live pinned publisher index and exact announcement, series versus package association, selected exact findings, patch gaps and offline CLI parity. |
| C38.12 | §68 | T-009e3 verifies exact pinned 3.50 SDK guide bodies, publisher timeline, scope, complete and incomplete selected guide evidence, and exclusion of package and patch-mismatched requests. |
| C22.6–C22.7 | §§39, 49 | T-006f verifies configured strict Flutter ARB syntax, bounded nested expressions, source and translation placeholder evidence, unsupported review states and unchanged ARB bytes. |
| C38.13 | §68 | T-009e4 verifies the live pinned 3.47.9 changelog as exact supplemental 3.47.8 evidence and preserves the missing original tag heading, with offline selection and scope checks. |
| C38.14 | §68 | T-009e5 verifies live Flutter Xcode sources and offline replay for the five reviewed releases. Upgrade plans attach target policy only alongside detected Apple platform directories. |
| C38.15 | §68 | T-009e6 verifies exact CocoaPods thresholds from live pinned Flutter source, offline replay and read-only Podfile path evidence. Effective CocoaPods or Swift Package Manager use and native builds stay pending. |
| C52.3 | §§11, 62, 82 | T-011a verifies scoped read-only local profile bundle inspection, exact normalized version, SHA-256 evidence, collision and unsafe input refusal. Installation and trust remain open. |
| C22.8 | §§39, 49 | T-006g verifies configured Flutter generation and widget behavior for typed localized messages, locale dates and LTR/RTL in an independent synthetic fixture, preserving each original ARB byte during the CLI checks and Flutter acceptance. |
| C38.16 | §§67, 68 | T-009e7 verifies exact Flutter Windows source capture and offline archive matching for the Visual Studio, workload, component, CMake generator and SDK detection policies. Windows installation and build evidence remain pending. |
| C38.17 | §§67, 68 | T-009e8 verifies the exact stock Linux app template's CMake minimum, C++ feature level and GTK pkg-config declaration, plus read-only declaration presence and source/target matching. Native builds remain pending. |
| C22.9 | §39 | T-006h verifies configured Flutter ARB duplicate values, exact decoded equality within catalogs, bounded advisory key groups, incomplete and ambiguous cases, stable duplicate-key behavior and byte preservation. |
| C22.10 | §39 | T-006i verifies advisory unused candidates, analyzer-matched generated getters and methods, incomplete-coverage gaps, selected-file scope and unchanged inputs. |
| C22.11 | §§39 and 49 | T-006j verifies deterministic key-only configured untranslated candidates, separate missing errors, invalid catalog gaps, bounded output and byte-preserving offline operation. |
| C22.12 | §§39, 49 and 88 | Review a source-only insertion with exact approved fingerprints, strict placeholder checks, private original retention and unchanged translations. T-006k verifies the Linux review and apply; actual generated accessor and corrected native CI passed. |
| C22.13 | §39 | T-006l uses an exact prepared SDK and an isolated configured ARB snapshot to preview output digests. The standalone Flutter fixture matched direct generation. Integrated local smoke and the exact Flutter fallback job passed. |
| C22.14 | §§39 and 88 | T-006m binds the cached Dart executable, Flutter tool snapshot, catalogs and output bytes to a reviewed plan. Publication checks current protections and output digests, and leaves interrupted writes in the creation journal for review. |
| C22.15 | §39 | T-006n verifies bounded, redacted direct literal candidates bound to resolved Flutter parameters in explicitly selected Dart files. Scoped Linux, real Flutter and exact Flutter fallback evidence passed. |
| C22.16 | §§39 and 49 | T-006o captures one selected literal with optional resolved String placeholders and publishes a reviewed ARB draft with source and catalog checks. Scoped CLI, real Flutter add handoff and full CI passed at 6c254d2. |
| C22.17 | §§39 and 49 | T-006p records missing and blank entries with supported ICU placeholder roles in a reviewed JSON draft for one target ARB. CLI and real Flutter verified byte preservation. |
| C22.18 | §§39 and 88 | T-006q compares the exact completed transaction, current files and staged Flutter output. Unrelated receipts, local edits, incomplete sets and protected destinations cannot supply a baseline. |
| C22.2 / T-006r | §49 | The offline fixture selects a resolved String interpolation, hands the reviewed draft to source addition and checks the missing Arabic translation after widget execution. Real Flutter 3.50.1 verified this offline DevKit path at a4d591f. |
| C22.19 | §§39 and 88 | T-006s binds one changed locale to the completed output set, candidate, inputs and prior transaction. Private original, successive Flutter publications and interrupted verification passed on Linux. Ubuntu, macOS, Windows and Flutter passed in [run 51228271355 at 17a3e25](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51228271355). |
| C22.20 | §§39 and 88 | T-006t checks completed and interrupted refresh manifests, compares the predecessor and current files with protection checks, and verifies read-only original, refreshed, changed and unavailable outcomes. |
| C22.21 | §39 | T-006u groups country-specific catalogs into their language outputs, verifies exact SDK hashes and exercises regional widget selection, inherited formatting and direction. |
| C22.22 | §39 | T-006v verifies exact Flutter script, script-country and language generation, typed overrides and script-parent inheritance on zh, zh_Hant and zh_Hant_TW. |
| C22.23 | §39 | T-006w reports script then language inheritance separately from direct gaps. The compiled CLI identified the same four inherited messages exercised by the SDK widget fixture. |
| C22.24 | §39 | T-006x exercises typed positive and negative decimal values and English and Arabic plural branches through actual Flutter generation and rendering. |
| C22.25 | §39 | T-006y reviews one supplied translation for a configured missing or blank target entry. Verifies placeholder role compatibility and binds exact inputs without writes, AI or translation quality claims. |
| C22.26 | §§39 and 88 | T-006z binds a missing-slot insertion to the reviewed replacement, rechecks exact inputs under the native writer and retains the private original. The full Linux Flutter smoke passed. Ubuntu, macOS, Windows and Flutter passed in [run 51228271355 at 17a3e25](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51228271355). |
| C22.27 | §§39 and 88 | T-006aa rewrites only the blank string value, preserving escaped key spelling, BOM, CRLF and the private original. Linux CLI and real Flutter passed. The compatible native and Flutter matrix passed in [run 51229639300 at 148fcaa](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51229639300). |
| C22.28 | §39 | T-006ab recognizes fil, fil_PH, gsw and gsw_CH. Grouped fingerprints match Flutter SDK output, regional typed accessors inherit the base date, and both regional review targets preserve exact project files. |
| C22.29 | §39 | T-006ac captures exact header-file bytes beneath the configured ARB directory. Direct and staged Flutter hashes match. A header-only edit refuses stale approval and preserves the project. |
| C22.30 | §§39 and 49 | T-006ad extracts braces and apostrophes with configured Flutter escaping, preserving typed placeholders and exact actual Flutter rendering. Ambiguous leading apostrophe and brace sequences require a reviewed manual ARB. |
| C22.31 | §§39 and 88 | T-006ae captures bounded SDK report bytes and publishes them with Dart files through the existing reviewed create-only receipt. Verified path conflict refusal, direct Flutter match, no preview writes, and occupied and protected destinations. |
| C22.32 | §§39 and 88 | T-006af binds an unchanged report to the full receipt, includes it in drift and recovery inspection, and refuses a report-only or mixed refresh before publication. Linux and Flutter passed. All four exact CI jobs passed in [run 51915900318 at e7400b3](https://github.com/ahmedemara231/cli_dev_kit/actions/runs/51915900318). |
| C22.33 | §39 | T-006ag verifies explicit String selectors and nested int plural counts, target-local plural categories and shared selector fallback. Review refuses role changes or missing fallbacks. Actual Flutter widgets and direct SDK hashes matched. |
| C22.34 | §39 | T-006ah reports compatible role changes with warning-level source/target roles, including dropped plural, added select and flattened date syntax. Existing type conflicts remain errors. Catalog content and bytes stay unchanged. |
| C22.35 | §39 | T-006ai audits explicitly supplied Easy Localization JSON assets with the standard exact dotted-key precedence. Verified direct key coverage, duplicate and unsafe path refusal, byte preservation and real default-loader widgets. |
| C22.36 | §39 | T-006aj verifies opt-in positional counts and named token sets, capped evidence and default behavior. English and Arabic Easy Localization 3.0.8 widgets confirmed substitution and unresolved markers. |
| C22.37 | §39 | T-006ak verifies repeated key offsets and bounded repeated value groups in explicit Easy Localization assets. Exact root lookup takes priority and ambiguous value comparisons are withheld. |
| C22.38 | §§39, 88, 89 | T-006al binds the chosen path, exact successor, full generation and deferred paths. Linux two-receipt and refusal tests, the Flutter 3.50.1 replay and the full CI matrix at a0989bd passed. |
| C36.1, C36.2 | §§66, 88 | Partial. Staged, unstaged, untracked and upstream evidence and journaled creates are verified. Feature checkpoints, conditional recovery and interruption across supported mutations remain open. |
| C36.8 | §§66, 88 | T-010a exports incomplete create plans and validated claims with per-path current evidence, effective protections, conflict dispositions and explicit review requirements. Journal CLI and service tests passed. |
| C52.4 | §§11, 62, 82, 86 | T-011b verifies exact versioned local bundle export, independently inspected deterministic output, project-relative resources, protected scoped writes and unchanged active selection. |
| C52.5 | §§11, 82, 86 | T-011c verifies source and normalized catalog digests, version-scoped resource paths, effective protection, occupancy and unsafe conflicts. Project bytes and active selection stay intact. |
| C52.6 | §§11, 82, 86, 88 | T-011d verifies exact local approved publication, protected paths, interrupted retry and competing writers. Active selection stays independent. |
| C52.7 | §§11, 82 | T-011e verifies exact historical Git scope, regular raw objects, SHA-1 and SHA-256 Git IDs, bundle member digests, collision and unchanged project and Git state. |
| C52.8 | §§11, 82, 86, 88 | T-011f verifies exact historical install and receipt identity, non-destructive same-source retry, local receipt compatibility, Git state preservation and independently approved profile pin update. |
| C52.9 | §§11, 82, 88 | T-011g compares the exact deterministic receipt and expected installed bytes using a reviewed local or Git descriptor. Tests cover provenance, changed, missing and unsafe paths, and read-only behavior. |
| C52.10 | §§11, 82, 86 | T-011h verifies declared Dart and cached Flutter constraints against the exact bundle member before installation, independent of the installed version and working tree. |
| C38.18 | §§67, 68 | T-009e9 verifies Java and external Kotlin Gradle Plugin thresholds and applicability using exact legacy cache replay across all five reviewed Flutter revisions and preserves actual Android runtime checks as pending. |
| C38.19 | §§67, 68 | T-009e10 verifies scoped exact lockfile versions, source classification, reviewed changelog matching, explicit gaps, redacted alternate origins and lockfile preservation against actual Flutter Pub resolution. |
| C38.20 | §68 | T-009e11 verifies bounded live pub.dev version provenance, canonical archive identity and declared digest, retraction and historical fields, explicit unavailable evidence and offline plan and release parity without fetching archive bytes. |
| C38.21 | §68 | T-009e12 verifies bounded live pub.dev archive capture and offline replay with the recorded published digest. It inspects a regular root changelog in memory and reports explicit absence, malformed or unsupported content and bounds, with project compatibility pending. |
| C38.22 | §68 | T-009e13 identifies a captured archive as an exact recorded lockfile match only for the same pub.dev package, version and SHA-256. Verified using an actual Dart Pub lockfile and synthetic missing, alternate-source and conflicting evidence cases. Target compatibility remains pending. |
| C38.23 | §68 | T-009e14 locates an exact publisher version section in the verified root changelog and reports explicitly labeled findings by line and category. Handles supported version headings, duplicates, Markdown literal content and unlabeled lines with explicit evidence boundaries. |
| C38.24 | §68 | T-009e15 replays inclusive exact package intervals from original pub.dev listing bytes, preserving prereleases, build suffixes and retraction. Matches selected archive and changelog evidence against each row's published digest and reports coverage gaps without network access or project writes. |
| C38.25 | §§67, 68 | T-009e16 attaches exact offline package interval evidence to Flutter planning and matches the observed lockfile baseline by source, version and published digest when available. It records match scope, conflicts and pending target resolution without running the solver. |
| C38.26 | §68 | T-009e17 binds unclassified line ranges to the verified exact SDK source URL, digest and heading. It preserves primary and supplemental origin, capped coordinate counts and unresolved source gaps. |
| C38.27 | §68 | T-009e18 binds Flutter 3.47.8 and 3.50.1 reviewed findings to exact patch lines and digests. T-009e19 extends verified coverage to 3.47.7 and 3.47.9 using matching tag and immutable revision sources. Missing or mismatched source states and publisher labels remain distinct. |
| C38.28 | §68 | T-009e20 binds reviewed Dart 3.13.5–3.13.7 changes to exact revision-pinned changelog lines, separating structural observations. Verified in the combined offline SDK release and upgrade plan replay with the Dart inventory and explicit negative source evidence. |
| C38.29 | §68 | T-009e21 binds six Dart 3.14.0 findings to the exact changelog. T-009e22 reviews remaining library lines and T-009e23 reconciles tools and compiler lines, including 47 reviewed coordinates beyond the raw range cap. The exact section accounts for all 200 publisher-unclassified lines while preserving date uncertainty and unverified project applicability. |
| C38.30 | §68 | T-009e24 binds seven Flutter 3.50.0 findings to exact official release lines and six guides. T-009e25 verifies 52 Android lines, T-009e26 verifies 43 desktop lines, T-009e27 verifies 65 Web lines, T-009e29 verifies 90 iOS lines with distinct Xcode and CocoaPods policy, and T-009e30 verifies all 17 Material lines alongside separate standalone package sources. T-009e31 verifies 11 documentation lines and 69 structural contributor credits. T-009e32 through T-009e37 verify all 278 Tooling lines from 574 through 851. T-009e38 through T-009e43 verify all 273 Framework lines from 13 through 285. T-009e44 through T-009e50 verify all 354 Other changes lines from 869 through 1222. The exact Flutter 3.50.0 review is complete. Runtime applicability and broader range and package evidence remain open. |
| C38.31 | §68 | T-009e28 uses the verified Web safe-area guide and bounded static `web/index.html` evidence to identify a `viewport-fit=cover` review during an upgrade crossing Flutter 3.50.0. It verifies missing guide, unsafe or ambiguous inputs, file preservation and pending browser behavior. |
| C38.32 | §68 | T-009e51 compares an explicit candidate lockfile with the selected package target endpoint. Real Dart Pub locks match published source, versions and archive digests. Read-only reports preserve independent baseline and candidate observations and pending target execution and runtime compatibility. |
| C38.33 | §68 | T-009e52 compares bounded baseline and candidate lockfile inventories. It verifies a recorded public package version change from real Pub locks, retains unknown and alternate source evidence, and protects raw descriptors and existing file bytes. |
| C38.34 | §68 | T-009e53 attaches paired lockfile changes to an explicit Flutter upgrade plan. It verifies matching selected evidence, pending unrelated changes, absent or conflicting inputs and identical default plan data without the new option. |
| C38.35 | §68 | T-009e54 accepts a bounded explicit package interval manifest. It verifies independent matching of actual public package changes against Pub locks, manifest provenance, duplicate and unsafe input rejection and compatibility of the existing single-interval plan. |
| C38.36 | §68 | T-009e55 verifies observed descending package ranges in a Flutter plan, with matching public endpoints, ordered intermediate evidence, unchanged standalone forward rules and no changes to project files. |
| C38.37 | §68 | T-009e56 verifies complete review of the archived collection 1.19.0 and 1.19.1 publisher sections with exact artifact, changelog and line evidence. Both observed Pub lockfile directions replay offline and a substituted archive remains unreviewed. |
| C38.38 | §68 | T-009e57 verifies both published http releases, seven findings across 11 exact archive changelog lines and publisher attribution for the breaking charset change. A combined offline plan matches both reviewed package transitions to their recorded locks. |
| C38.39 | §68 | T-009e58 verifies selected public package Dart constraints against exact archived target Dart with allowing, excluding and unavailable outcomes. Focused offline tests preserve recognized metadata gaps and keep compatibility pending. |
| C38.40 | §68 | T-009e59 verifies selected package Flutter dependency constraints against the exact requested target under revision-pinned Pub policy. Official flutter_svg archive replay observes allowing, excluding and boundary targets. A synthetic SDK cache run corroborates the pinned Pub solver policy. |
| C38.41 | §68 | T-009e60 verifies both published flutter_svg releases, four findings on four exact archived lines and combined offline package and SDK results across three official Flutter targets. T-009e61 verifies actual Flutter Pub resolution and lockfile replay for the isolated target fixtures. Rendering and general project resolution require further evidence. |
| C38.42 | §68 | T-009e62 compares the recorded SDK sections from both actual Flutter Pub locks. It distinguishes the constraints of the locked package set from a single package's declaration, parses the historical Dart field and retains unknown SDK origin and runtime outcomes. T-009e63 adds combined replay with the exact SDK range and independently captured platform policies. |
| C38.43 | §68 | T-009e64 derives primary SDK capture identities from selected official Flutter and Dart inventories. Offline replay verifies inventory-only releases, explicit precedence, exact capture identity, safe bounds and unchanged evidence and inputs when the new option is omitted. |
| C38.44 | §68 | T-009e65 derives pinned Flutter supplemental, migration, index and platform sources alongside primary SDK guidance. Automatic replay matched explicit selection across 43 official sources. Omitted files and conflicting archive revisions preserve gaps. |
| C38.45 | §68 | T-009e66 acquires only eligible missing captures. Live and focused tests verify preview, offline refusal, protected and competing writes, partial evidence, successful file digests and retry into the same directory. |
| C38.46 | §68 | T-009e67 checks literal Linux target CMake, C++ and GTK declarations against exact reviewed policy. Generated and modified scaffold replay verifies source lines, digests, comparison outcomes and read-only behavior, while native runtime remains pending. |
| C38.47 | §68 | T-009e68 verifies scoped Android Kotlin plugin comparisons, including explicit built-in behavior and unresolved declarations. |
| C38.48 | §68 | T-009e69 verifies literal scoped app-level Kotlin declarations, disabled application, settings-only evidence and unresolved aliases. |
| C38.49 | §68 | T-009e70 verifies scoped Kotlin plugin alias and version evidence from the conventional Android catalog, including normalized references, conflicting keys and input digests. Effective Gradle resolution remains pending. |
| C38.50 | §68 | T-009e71 verifies independent external KGP policy results for the app catalog version and retains distinct settings, applicability and pending runtime evidence. |
| C38.51 | §68 | T-009e72 verifies exact app AGP catalog provenance and policy, separate settings data and unresolved effective KGP and runtime evidence. |
| C38.52 | §68 | T-009e73 verifies exact Flutter 3.50.2 patch lines, both independent Dart 3.14 patch notes, combined offline host archive replay and explicit native and runtime gaps. |
| C38.53 | §68 | T-009e74 verifies exact Flutter 3.50.2 native source revision and bytes, rejected prior-revision URLs, six-platform planning and explicit runtime gaps. |
| C38.54 | §68 | T-009e75 binds a static delegate prediction to exact Flutter 3.50.2 archive and release notes. Actual generator fixtures verify standalone and framework selection, while project execution stays pending. |
| C38.1, C38.4, C38.5, C38.42 | §68 | T-009e76 refreshed the expanded combined evidence through Flutter 3.50.2 and real Pub endpoints. Coverage outside the reviewed sources, unselected package applicability and actual native runtime remain open. |
| C38.55 | §68 | T-009e77 verifies independent read-only baseline and candidate lock comparison, recorded target constraints, package evidence gaps and absence or unsafe path handling. |
| C38.56 | §68 | T-009e78 verifies bounded package capture selection and exact digest association for actual hosted transitions, retaining distinct archive, interval, unsupported-source and runtime gaps. |
| C38.57 | §68 | T-009e79 verifies bounded live acquisition, read-only preview, offline refusal and create-only protected retry for observed public package intervals. The real Flutter lock pair verified an offline replay with both published archive digests. |
| C38.58 | §68 | T-009e80 verifies complete digest-bound meta publisher coverage for both exact releases and compiled offline replay against a fresh real Pub lock pair. Withholding one archive leaves only the meta interval partial. |
