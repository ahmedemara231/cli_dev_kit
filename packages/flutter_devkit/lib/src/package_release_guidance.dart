typedef _PackageFinding = ({
  String id,
  String category,
  String summary,
  int line,
});

/// Reviewed release findings from the exact published package changelog.
final class PackageReleaseGuidance {
  const PackageReleaseGuidance._(
    this.name,
    this.version,
    this.revision,
    this.sha256,
    this._findings,
  );

  final String name;
  final String version;
  final String revision;
  final String sha256;
  final List<_PackageFinding> _findings;

  static Iterable<PackageReleaseGuidance> get flutter350Packages =>
      _catalog.values;

  String get sourceKind => 'package:$name';

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/packages/$revision/packages/$name/CHANGELOG.md',
  );

  static PackageReleaseGuidance? forVersion(String package, String version) =>
      _catalog[(package, version)];

  Map<String, Object?> report() => {
    'package': name,
    'version': version,
    'status': 'reviewed_findings',
    'project_applicability': 'unverified',
    'exact_section': {'heading': version, 'line': 1},
    'findings': [
      for (final finding in _findings)
        {
          'id': finding.id,
          'category': finding.category,
          'summary': finding.summary,
          'line': finding.line,
        },
    ],
  };
}

const _catalog = {
  ('material_ui', '1.0.0'): PackageReleaseGuidance._(
    'material_ui',
    '1.0.0',
    'b3006bca0ec0ef1a0ad64aa3455156bf08631893',
    '44d8f18a0e982e5ef7e5541427f4242432f4e4b00f8f2b014acd60433bae2136',
    [
      (
        id: 'material_ui_100_stable_release',
        category: 'dependency',
        summary: 'Promotes the standalone Material package to version 1.0.0.',
        line: 4,
      ),
    ],
  ),
  ('material_ui', '1.1.0'): PackageReleaseGuidance._(
    'material_ui',
    '1.1.0',
    '670ec91003905204b9dbe7013a3e2c7d887315fa',
    '377e2779b43e4fb7fcaa7922feddef11d5ba5f3a768db0df89e4e2dbb0946c8d',
    [
      (
        id: 'material_ui_110_shader_assets',
        category: 'dependency',
        summary:
            'Declares the ink_sparkle shader asset and removes the '
            'stretch_effect shader.',
        line: 4,
      ),
      (
        id: 'material_ui_110_search_anchor_viewport',
        category: 'dependency',
        summary:
            'Expands the SearchAnchor overlay to full-screen when the '
            'viewport changes size.',
        line: 7,
      ),
    ],
  ),
  ('cupertino_ui', '1.0.0'): PackageReleaseGuidance._(
    'cupertino_ui',
    '1.0.0',
    '37f3c40d2196c1a35b89bd14e33f06d5359867ae',
    'b181bdd145db3eac377b3ad20e62f7e43e17396581286b695eef50caeeb0f5ac',
    [
      (
        id: 'cupertino_ui_100_stable_release',
        category: 'dependency',
        summary: 'Promotes the standalone Cupertino package to version 1.0.0.',
        line: 4,
      ),
    ],
  ),
};
