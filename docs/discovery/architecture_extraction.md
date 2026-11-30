# Architecture discovery

Initial source is the existing GitHub checkout on `codex/flutter-devkit`, with CLI code at `packages/flutter_devkit`. The package defines a pure Dart entry point, versioned project configuration, local profiles/generators, resolved symbol discovery through the Dart analyzer, OpenAPI import and generation, and read-only workflow and MCP services. It is a separate package from the Flutter starter alongside it.

The starter and bundled packages are existing repository content. Their presence supplies no canonical private architecture authorization or guaranteed contracts. The approved private skills, Flutter Base, historical private project sources, Figma inputs and migration guidance were not supplied. Historical identifiers in §§83–84 require reconciliation against actual approved sources before a private profile can claim support.

Use the minimal profile and synthetic fixtures already present as public baselines. The architecture review for each capability must cite the actual API signatures, imports, state and cache ownership, UI conventions, observed conflicts and tests relevant to that slice.

T-005a added `devkit architecture discover` for project-relative directory observations, declared dependency names, configured policy identifiers and resolved local infrastructure evidence. Its output distinguishes observed facts from directory-name inferences. This supports independently authored fixtures. It does not establish the canonical private architecture, and dependency declarations alone do not establish actual state management or ownership conventions.
