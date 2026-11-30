# Blockers and unavailable inputs

| ID | Requirement affected | Current limit | Independent path |
| --- | --- | --- | --- |
| BLK-01 | §§4, 5, 83 and 84 private reference material | No approved canonical private skills, base contracts or designs were supplied for this checkout. | Use the public minimal profile and independently authored profiles and fixtures. |
| BLK-02 | C18, C23, E15–E17 live verification | No live provider credentials or approved design artifacts were supplied for the baseline. | Use versioned adapter reports and controlled contract tests as in T-007b. Live capability and authentication checks still require supported providers and authorized credentials. |
| BLK-03 | C42, E11, E13 native builds and renders | The local host is Linux. Native Apple and Windows toolchains and actual rendering evidence have not been verified. | Use supported CI hosts and deterministic source and fallback tests. |
| BLK-04 | §96 publication | License selection and pub.dev publication require owner approval. | Prepare and inspect package artifacts and dry-run locally when applicable. |
| BLK-05 | §96 package identity | pub.dev already lists an independently published `flutter_devkit` package at version 0.3.0. | Keep path-based activation. The public package requires an approved available name and license. |
| BLK-06 | §88 destructive recovery | Pure Dart has no atomic compare-and-delete tied to an open file handle. Matching bytes and path metadata can survive an identical replacement. | Keep recovery read-only. A platform-specific protocol needs independent adversarial replacement tests before any destructive operation. |
