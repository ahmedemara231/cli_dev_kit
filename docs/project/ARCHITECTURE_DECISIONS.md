# Architecture decisions

## ADR-001 — Standalone pure Dart CLI in the existing repository

Accepted from the established implementation. Keep the package at `packages/flutter_devkit/`, with Flutter runtime exercised through generated fixtures. A root package replacement would disturb the existing Flutter starter. Applicable to C01, C11, C45 and E35.

## ADR-002 — Profile-owned architecture and explicit behavior bindings

Accepted from §§3, 6, 11, 16 and 34. The universal CLI owns deterministic services and validation. Profiles supply architecture conventions, and applications own transport, permissions and business behavior until verified bindings exist. Public fixtures are independently authored. Applicable to C02, C11, E06, E07 and E24–E26.

## ADR-003 — Scoped public GitHub continuation

Owner approved publishing the full specification and owner execution instructions to `codex/flutter-devkit` on the existing public repository. Use that branch and PR #1 for ongoing implementation checkpoints. The approval applies to these project documents. Conditional private input remains subject to its own authorization. Package publishing requires separate approval. This implements Appendix A and the owner’s release boundaries.

## ADR-004 — Append-only project decision records

Accepted for C06. Store normalized versioned local decisions by stable ID. Preserve the original record when a later accepted record explicitly supersedes it. Derive effective status from validated history. The history can report a conflict when concurrent or external writes introduce competing successors. Feature planning selects effective accepted decisions linked to the exact recorded feature. Opt-in link inspection checks local feature, effective rule, active skill, configured template file and related ADR identities. Stored skill and template references stay readable if their target later becomes unsafe. New imports project-scope the supplied paths. This evidence reports record existence independently of authority, approval and implementation status. Explicit logical generator IDs share the effective catalog with path references. Feature planning reports discrepancies with current linked authorities and separately surfaces recorded rejection with a pending approval step. The tool resolves exact references. Semantic interpretation of prose remains review work. Cooperating CLI writers serialize on the project decision lock and revalidate scope, input and supersession. A flushed sibling stage is published via native create-only hard linking. Unsupported filesystems refuse publication, and interrupted stages never count as catalog decisions. Direct noncooperating catalog modifications are detected when history is read.

## ADR-005 — Create plans and successful-write receipts

Accepted for C32 and C36. Publish a versioned plan before writes and immutable receipts after each observed successful create. Keep expected hashes and paths, with no source file bodies. A matching hash without a receipt is uncertain. Inspect current output with scoped paths and bounded hashing. This first integration is opt-in for `make`. The journal supplies evidence for later recovery and does not authorize file deletion. Full power-loss durability and safe transactional rollback remain open.

### Reviewed localization publication and refresh

T-006m records the first create-only publication with all generated hashes.
T-006q and T-006s require exact current bytes and a reviewed regeneration
digest binding that receipt, SDK, configuration, catalogs and generated
outputs. A single changed locale uses the native replacement writer under
the localization edit lock. The writer stages a private original before a
new create transaction records the metadata manifest, including the intended
backup path and both file sets. A failure before replacement may remove
unused staging. An attempted replacement retains recovery evidence.

The transaction records creation of the manifest. Completion additionally
requires checking the inputs, all published outputs and the manifest after
replacement. Only a complete receipt with matching bytes supplies the next
baseline. The journal alone cannot prove ownership or authorize a write.
Multi-file updates, changes to the entrypoint, arbitrary competing edits
after final checks and power-loss durability remain outside this gate.

T-006al allows one explicit locale selection when several locale files differ.
The reviewed digest covers both the complete SDK output and the exact
one-file successor. The existing manifest records the actual successor.
The entrypoint and configured report must match the original publication.
Each deferred locale needs a fresh comparison and approval using the new
transaction. An unfiltered comparison establishes whether any changes remain.

## Recovery evidence and ownership

At T-003f, DevKit keeps automatic journal recovery read-only. Digests, stable same-handle length, and surrounding metadata support review. They cannot establish operation ownership for an identical replacement. A future destructive workflow needs a platform-specific ownership and race protocol with verification.

## Configuration replacement preview

The explicit from-file edit preview validates and hashes the same bounded
bytes for both existing configuration and candidate. Its output contains
two digests and a proposed or unchanged state. Changed candidates respect
effective protections from the live baseline configuration. Applying a
preview requires fresh digest and protection checks, serialization and
file replacement that preserves permission and recovery guarantees.

The Linux writer acquires an OS lock in private, Git-ignored configuration
edit storage. It stages the approved bytes and a byte-exact original backup,
checks same-filesystem placement and native mode, owner and group, then
rechecks the live inputs and performs a single atomic rename. It retains
the backup if publication or verification becomes uncertain. The lock
serializes cooperating DevKit processes. Arbitrary external writes after
the final check and power-loss durability remain outside the verified scope.

On macOS the shared transaction uses BSD metadata tools to verify and
reproduce owner, group and mode. It refuses nontrivial ACLs or BSD flags
on checked entries. The private directories must pass the same checks.
Other extended attributes are outside the preserved metadata contract.

Windows recovery directories and files must each have an explicit protected
current-user-only DACL at creation. A private directory alone cannot establish
file privacy when a principal has traversal bypass. Verify the owner and DACL
through a no-follow handle and reject unexpectedly broad grants. The Windows
CLI applies the original owner, group and discretionary ACL to an exclusively
held staging handle. It verifies the descriptor before the same-volume NTFS
rename and again after publication. The backup remains individually private
after a successful or uncertain publication. If permissions cannot be
reproduced, the writer refuses before publication. The scoped native Windows
gate verified this path on NTFS.

## ADR-006 — Separate managed skill versions from active selection

An explicit versioned install derives its identity from the validated skill name and exact Semantic Versioning label in `metadata.version`. Store records under `.devkit/skill-versions/VERSION/NAME/`. Lowercase the version directory for portable collision handling and retain the exact label in the manifest. Create resource files before publishing the manifest, retain create-only conflict checks, and validate identity on load. The existing `skills` paths remain the source of active selection. An install does not change project configuration.

## ADR-007 — Recorded profile provenance in feature specifications

Accept schema v1 feature records in their existing shape. Schema v2 requires `profile` and `profile_version` keys. A null value records unknown provenance, and a version requires a profile ID and an exact Semantic Versioning label. Recorded values describe the specification and do not choose the active project profile. Portable context carries both v2 values in the nested feature. The portable envelope retains its own version and byte budget.

An explicit v1 migration creates a separate v2 candidate through the existing protected create pipeline. The migration preserves the input and initializes provenance to unknown. An active record replacement requires its own safe edit workflow.

Feature plans compare recorded v2 provenance with the effective project identity and exact version. A mismatch or unknown value adds a pending review step. Plans disclose the comparison result and keep active configuration out of portable output. An exact provenance match does not establish feature readiness.

Schema v3 retains recorded profile provenance and requires explicit `navigation` and `permissions`. A section can be unknown, empty, or contain typed records. Explicit migration to v3 initializes both sections to unknown and retains provenance from v2. The migration command defaults to the existing v1-to-v2 path. Plans carry declarative requirements with pending review. Permission descriptions carry no authority to grant access. The existing portable envelope includes both sections in its redaction, fingerprint and byte budget.

Active feature edit review uses exact raw SHA-256 for the existing scoped record and explicit candidate. Changes are reported as validated field names, with key absence distinct from an explicit unknown. This keeps a read-only review useful for both schema changes and formatting changes. Effective protected paths apply to proposed edits.

The reviewed feature writer uses the native replacement engine with a dedicated private `.devkit/feature-edits` recovery directory and project lock. It revalidates both approved inputs and effective protections before publication. The candidate remains untouched. A retained backup can serve as the candidate in another reviewed edit.

## ADR-008 — Create-only managed rule versions

Store validated exact rule manifests under `.devkit/rule-versions/`. The filename is the lowercase SHA-256 digest of the compact UTF-8 JSON array containing the exact ID and version. Both labels remain in the record. Digest filenames provide one portable path per exact identity, including labels that differ by case. The effective profile and project rule list continues to supply active definitions. Managed installation uses configured protections without changing active selection.

The project `rule_versions` map selects exact managed definitions in the effective configuration. A selected version replaces the same profile rule. Competing explicit inline and managed definitions for the same ID produce a configuration error. Rule installation can supply a missing selected record while still applying profile and project write protections.

## Changed-only validation evidence

Fast changed-only validation reuses the read-only Git inventory. Project-relative paths drive rule scope, including old rename paths for protection checks. The worktree provides current source contents. Required paths stay project-wide. The change set states whether the inventory is available, partial or unavailable. The local inventory excludes committed ranges, ignored files and dirty submodule worktrees.

## ADR-009 — Scoped source fingerprint baselines

Store explicit source baselines under `.devkit/registry/index/ID.json` using
the same guarded create pipeline as other project records. The version 1
record preserves sorted configured roots, source fingerprints, coverage
findings and the capture limits. A partial capture remains partial on
inspection. The content digest identifies the stored bytes. Inspection
validates the bounded record and reads it without current configuration or
source discovery.

A baseline comparison reports known digests independently of coverage.
Membership additions and removals require matching configured roots and
complete inventories on both sides.

Opt-in Git observation uses source baseline version 2. An
exact clean recorded revision describes observed scoped Git state. Ignored
inputs and changes between observations remain outside that evidence.

Incremental refresh previews label carried hashes separately from current
observations. Changed dependency or configuration inputs require broader
refresh evidence before a proposal can be persisted.

Eligible refresh outcomes use a separate immutable record under
`.devkit/registry/index-refresh/ID.json`. The record retains the original
baseline digest and both Git revisions. Each fingerprint carries its observed
or carried designation. The original baseline remains an exact reference.

## Captured conditional declarations

New core graph captures can store normalized `report.conditional_directives`
in schema v2. Older v2 readers already ignore extra contract report fields.
Older records lack conditional evidence and remain readable. An explicit
empty list records an observed empty scope. Preserve alternative precedence,
resolved edge independence, and the presence of condition comparisons while
keeping their literal values out of the record.

## Guarded scoped reanalysis

Use the existing analyzer resolver for a selected affected-path set.
Reanalysis checks the exact clean target revision, matching configured roots,
recorded file bytes and the absence of removed paths around analysis. It
collects selected unit evidence and can load dependencies to resolve those
units. Complete project-role resolution and ignored analyzer inputs require
other evidence.

An optional graph preview recombines unchanged captured units and selected
resolved units, keyed by exact source and canonical library identity. Check
the bounded refresh inventory bytes and retired paths around analysis. Carry
the original dependency and conditional directive evidence for unselected files.
A graph matched to a source baseline by scope and revision leaves ignored
analyzer inputs and historical input-byte binding outside the observation.

Store explicit incremental dependency graph records under
`.devkit/registry/index-resolved/ID.json`. Version 1 preserves exact source
refresh and base graph references, the target revision, selected and removed
paths, and scoped library units with evidence labels. Historical inspection
normalizes the dependency graph from bounded validated rows. Contract
signatures and role mappings retain their existing core snapshot format.

An opt-in rebuilt core graph can bind its source inventory through
`report.source_baseline` in schema v2. The reference contains the baseline
ID, digest and clean revision. Compare bounded inventories before and after
analysis and require complete matching resolved membership. Historical
inspection preserves the reference. Planning checks it when available.
Bound rebuilds record matching before and after observations of the exact
known root analyzer inputs in `report.analyzer_inputs`. Each path records
absence or a bounded byte count and SHA-256. An unavailable or changed
observation blocks publication. Historical graph inspection reads the saved
observations independently of the worktree. T-005av extends the five root
rows with reachable local options files. The optional includes list on each
options row records normalized project paths in declaration order. Read each
distinct path once per observation, then sort included file rows by path.
Compare by path and include edges. Missing, unsafe or cyclic local links
block publication. Earlier five-row captures remain readable and a current
local include absent from that evidence requires a fresh capture.
Workspace ancestors, package URIs, SDK inputs and transient changes between
observations remain outside this evidence.

A saved graph can serve as the next resolved base after compatibility
verification. The next graph stores the immediate predecessor as a typed
`resolved_refresh` reference with its exact ID, digest and target revision.
Historical inspection reads one normalized record. Compatibility checks
its own referenced source refresh without needing the entire graph ancestry.
If the selected base carries captured root analyzer inputs, preview and save
require matching observations around scoped reanalysis. Save repeats the check
before publication. The derived record preserves the matched evidence for the
next cycle. Earlier graphs without captured input evidence remain readable and
usable with their original coverage limits.

### SDK toolchain guidance sources

A reviewed Android toolchain capture selects an exact Flutter version and fixed upstream commit. Acquisition and replay both check the original source bytes against the reviewed digest. An archive range attaches the policy only with an unambiguous matching revision. These observations describe source policy and local declarations. Effective toolchains and builds require independent evidence. Xcode uses the same exact source and archive binding. Attaching that policy depends on detected Apple targets, while installed Xcode, effective SDK, signing and builds each remain pending. CocoaPods policy uses the same capture and archive rules. Podfile and lockfile observations describe exact scoped directory entries. Effective CocoaPods or Swift Package Manager use requires independent evidence.

Published package changelog evidence uses the same pinned digest and bounded replay, with a distinct cache field. The curated publisher bytes are checked against the published archive. Planning compares exact reviewed versions with direct declared constraints and marks alternate sources and overrides separately. A constraint match is advisory until dependency resolution.

Explicit public package metadata uses the supported pub.dev listing protocol and preserves bounded original bytes. The selected row must match the requested registry identity and canonical archive URL. Historical missing values remain explicit. Replay verifies cache integrity and keeps selected package rows independent of Flutter release applicability, publisher-supplied archive digests and verified archive bytes.

Explicit archive capture retains the validated listing and original compressed artifact together. Acquisition and replay compare the artifact to the digest declared by the exact listing row. The bounded scanner examines regular root changelog evidence in memory and rejects ambiguous candidates and unsupported archive extensions. Reporting separates byte integrity, changelog availability and project compatibility. Replay establishes consistency with recorded metadata.

The read-only plan uses one lockfile snapshot for curated design packages and explicitly selected public archives. The archive assessment requires an exact pub.dev version and matching artifact digest from that snapshot. Alternate origins and invalid digest values stay out of the report. Target resolution and compatibility require independent evidence.

Package version section evidence derives from the verified root changelog during capture and replay. The bounded Markdown scanner identifies supported exact headings and explicit labels and emits line coordinates and counts. Duplicate headings preserve uncertainty. Project applicability is an independent assessment.

Package interval inspection uses one original registry listing as the observed inventory. It requires exact endpoint identities and matches each optional archive to the digest in its corresponding listing row. Archive guidance gaps and retractions remain visible for all observed intervening releases. The recorded inventory date bounds the observation.

Flutter upgrade planning reuses the package interval evidence from explicitly selected inputs. It compares the baseline with the same scoped lockfile snapshot used for other package evidence. A published baseline digest is required for a digest match, and a source/version match is labeled when the listing omits that digest. Package selection and target compatibility remain distinct.

The selected package target exposes separate captured Dart and Flutter declarations. Dart uses exact bundled version evidence. Flutter compares the explicit target with Pub's dependency policy at the pinned source revision. For a parsed version range, the check preserves its minimum and inclusivity and omits its maximum. This comparison describes the selected public package as a dependency. Configured overrides, root policy, SDK detection and solving require separate evidence. [Pinned Pub implementation](https://github.com/dart-lang/pub/blob/eca8f8ada939be70f0be3189db31e421dd0be7fd/lib/src/pubspec.dart#L809-L832)

Observed lockfile SDK declarations describe the effective intersection of the locked packages' constraints. Replay compares the recorded ranges with the selected versions and retains the original bounds. Modern `sdks.dart` takes precedence over the historical Dart `sdk` field. The lockfile digest links the result to the observed bytes. Origin of SDK-sourced packages remains independently unverified. [Pinned Pub lockfile implementation](https://github.com/dart-lang/pub/blob/eca8f8ada939be70f0be3189db31e421dd0be7fd/lib/src/lock_file.dart#L113-L145)

The local SDK guidance directory opens only the canonical filenames derived from exact selected releases, inventory-backed Dart endpoints and applicable pinned Flutter guidance. Native capture selection requires the observed archive revision to match the reviewed revision. Each recognized input retains the same verified capture parser as explicit selection. Explicit captures take priority, and malformed files and identity mismatches remain visible in the selection report. Publisher coverage and archive availability are evaluated separately.

Range acquisition uses the same inventory-derived selection and the existing protected, create-only capture writer for each missing file. Valid and invalid existing inputs stay available for review. Preview preflights destinations without requests or writes. A failed source leaves independent successful files available for replay. An incomplete write remains visible and subsequent acquisition preserves it for explicit review.

Linux target applicability compares literal declarations in one bounded root CMake snapshot with the exact capture's stock template policy. The parser recognizes scoped CMake minimum, target C++ standard and GTK module evidence and excludes comments, embedded command text and dynamic values from comparisons. Source line and digest evidence describe the file. Included inputs, evaluated scopes, installed tools and native builds require independent observation.

Unclassified SDK note coordinates derive from the same scan as the existing counts and carry the selected exact source digest. Supplemental coordinates attach to the supplemental source and preserve the original missing section. The scanner retains 32 contiguous ranges and counts omitted lines.

Reviewed patch line coverage reuses the stable Flutter and Dart findings and matches an immutable source digest, exact heading and observed line coordinates before attaching each classification. A separately recorded structural line may count toward coverage. Publisher classifications, primary source gaps and scoped reviewed coverage remain distinct.

Minor-release reconciliation uses the same source checks. An observed publisher-labeled line supports a finding only when the categories agree. A matched publisher anchor stays outside the subtraction of reviewed unclassified lines.

For a matching pinned Dart or Flutter minor note URL and digest, the scanner confirms selected reviewed coordinates beyond the raw range cap while reading the exact section. The raw cap and omission count are preserved, and the review counts each observed line once. Flutter release-note anchors remain separate from guide-only findings and independently captured migration sources.

Web safe-area planning establishes the Flutter 3.50.0 transition from the selected release range and records the matching verified guide separately from local viewport observations. The project snapshot reader bounds `web/index.html` at 256 KiB. The HTML parser identifies static head elements and decodes attribute entities without loading scripts or resources. The report exposes the snapshot digest and normalized viewport-fit value while leaving effective viewport, browser insets and layout pending.

Flutter breaking-change index snapshots describe publisher series and package references. Announcement evidence is bound to the exact published release. Attach these through the same verified pinned source envelope, with the index reported once and release rows referring to the matched series. A series link alone leaves individual guide bytes and exact patch applicability unresolved.

## ADR-010 — Versioned local profile bundle

The descriptor binds one exact normalized installed profile and explicit resource bytes using SHA-256. Export delegates profile normalization to the local catalog, preserves each selected resource's project-relative layout inside the bundle, orders resource records by path and writes the descriptor after its members. The existing create-only preflight supplies effective path protections. A failed write can leave previously created files for review. Inspection requires intact matching bytes and a safe project scope. Future installation must recheck captured inputs, intended destinations and trust separately.

Local install preview uses the immutable catalog path and scopes resource destinations under `.devkit/profile-resources/ID/VERSION/`. The review binds the exact descriptor and source member digests and reports the normalized catalog digest separately. It uses the same create-only destination and effective protection checks as existing writes. Publisher trust, compatibility and publication require subsequent evidence.

Reviewed local installation publishes a deterministic receipt under `.devkit/profile-installs/ID/VERSION.json`. The approved descriptor digest binds member bytes and the receipt binds normalized output digests. Native create-only publication writes resources before the catalog entry. An exact retry accepts only matching receipt and output bytes, and refuses changed state. The preview describes fresh destination availability. A pending receipt is resumed with the same approved descriptor digest. Publisher trust, compatibility and activation remain separate.

Pinned Git inspection reads exact regular blobs from the selected project path within one full commit ID. It verifies stored Git object IDs and descriptor member digests independently. Executable modes are observed as raw bytes. The reader ignores replacement refs and uses local objects with transport and lazy fetching disabled.

Git installation plans keep the captured immutable blobs in memory through the shared publisher. The receipt records the exact commit, descriptor path and Git object IDs alongside existing SHA-256 digests. Existing schema-1 local receipts remain byte-compatible. A local copy, different path or different commit cannot reuse the Git receipt even when the payload bytes match.

## ADR-011 — Opt-in Mason source sections

For §20, `template_engine: mason` selects the in-process Mason 0.1.3 string renderer through `MasonSource`. Existing definitions retain literal substitution. The adapter validates every section before evaluating it. It passes only declared boolean selectors and chunk indices to Mason so HTML escaping and newline normalization cannot change Dart or user input. It inserts literal source and supplied values once, after selection. Paths and filenames keep the existing restricted grammar.

Bound each source to 8,192 tags, 32 nested sections and 16 MiB of rendered UTF-8. Support positive and inverted sections with exact true and false strings. Reject undeclared or malformed references even in inactive branches. This adapter does not load bricks, invoke hooks, evaluate lambdas, resolve partials or read external resources. Template pins cover original bytes. Imported definitions remain subject to configuration review and staged checks.

## ADR-012 — Profile role selection and suitability

An exactly pinned local profile may provide declarative `infrastructure_roles`. The project owns discovery roots and generator bindings. Profile import and catalog reload validate role syntax without scanning sources. The selected project resolves declarations and public exports afresh before generation. An explicit project mapping replaces the role's symbol, source and library selectors together. It inherits the method list unless the project explicitly supplies another list. This keeps a remapped symbol from silently losing required checks or retaining a source path from the old declaration.

Resolve identity before checking suitability. A method list cannot choose between ambiguous declarations. Check simple names for declared public instance methods or use an explicit non-generic signature with exact analyzer type text. Preserve positional argument order and normalize named arguments by name. Snapshot reads repeat the checks on captured evidence. Type identity, assignability and runtime behavior still require separate analysis and integration tests.

T-003bp extends ADR-012 with an optional nonempty map of public static fields to exact analyzer type text. A project remap inherits method and field requirements independently. Explicit local lists or maps replace only the corresponding inherited requirements. A static getter or an instance field cannot fulfill a declared static field requirement.

T-003br adds an alternative role contract for top-level variables. Require the declared variable kind and exact analyzer type text before binding. The profile type survives project remapping unless explicitly replaced. Variable roles cannot declare method or static field requirements.

T-003bv–ca apply ADR-012 to API widgets. Exact profiles may name logical slots. Project entries override the matching slot and explicit CLI choices override both. Only the project grants discovery roots. Resolve public identities first and check actual Flutter inheritance and constructor types in the analyzer session. An invalid selection stops generation. Omitted slots retain the existing fallback. Core snapshots record effective defaults only. A diff reports changed slots without treating a declaration as proof that a generated file uses it.
