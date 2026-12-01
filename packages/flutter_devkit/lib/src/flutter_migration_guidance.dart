/// Reviewed first-party index and migration evidence with pinned source bytes.
final class FlutterMigrationGuidance {
  const FlutterMigrationGuidance._(this._path, this.sha256, this._content);

  static const indexSnapshot = '2026-11-30';
  static const _revision = 'dfde013da04bed379184435885d7ce60e289e271';

  final String _path;
  final String sha256;
  final Map<String, Object?> _content;

  String get revision => _revision;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/website/$revision/$_path',
  );

  static FlutterMigrationGuidance? forSource(String kind, String version) =>
      switch ((kind, version)) {
        ('flutter-breaking-index', indexSnapshot) => _index,
        ('flutter-migration', '3.50.0') => _migration350,
        _ => null,
      };

  Map<String, Object?> report() => _content;
}

const _guideBase = 'https://docs.flutter.dev/release/breaking-changes/';
const _index = FlutterMigrationGuidance._(
  'sites/docs/src/content/release/breaking-changes/index.md',
  '5a4ea5927bb83814a91894e411064cbf6954d18de4d9984730a600e93fdab9e6',
  {
    'snapshot_date': FlutterMigrationGuidance.indexSnapshot,
    'coverage': 'publisher_index_only',
    'patch_scope': 'no_exact_patch_sections',
    'series': {
      '3.47': {
        'heading': 'Released in Flutter 3.47',
        'line': 61,
        'entries': [
          {
            'slug': 'opengles-render-to-texture-top-down',
            'title': 'OpenGL ES render-to-texture content is stored top-down',
            'line': 63,
            'reference_line': 67,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}opengles-render-to-texture-top-down',
          },
          {
            'slug': 'semantics-header-heading-level',
            'title': 'Update semantics header and headingLevel behavior on iOS and Android',
            'line': 64,
            'reference_line': 68,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}semantics-header-heading-level',
          },
          {
            'slug': 'remove-describeEnum',
            'title': 'Removal of `describeEnum`',
            'line': 65,
            'reference_line': 69,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}remove-describeEnum',
          },
        ],
      },
      '3.50': {
        'heading': 'Released in Flutter 3.50',
        'line': 41,
        'entries': [
          {
            'slug': 'dropdownbuttonformfield-enabled-parameter',
            'title': 'Added `enabled` to `DropdownButtonFormField` and made `onChanged` optional',
            'line': 43,
            'reference_line': 51,
            'scope': 'package_release',
            'package': 'material_ui',
            'package_version': '1.8.0',
            'guide_url':
                '${_guideBase}dropdownbuttonformfield-enabled-parameter',
          },
          {
            'slug': 'material-ui-and-cupertino-ui',
            'title': 'Migrate to standalone `material_ui` and `cupertino_ui` packages',
            'line': 44,
            'reference_line': 52,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}material-ui-and-cupertino-ui',
          },
          {
            'slug': 'restrict-android-engine-flags-release-mode',
            'title': 'Restrict Android engine flags in release mode',
            'line': 45,
            'reference_line': 53,
            'scope': 'flutter_series',
            'guide_url':
                '${_guideBase}restrict-android-engine-flags-release-mode',
          },
          {
            'slug': 'soft-hyphen-rendering',
            'title': 'Soft hyphens render at line breaks',
            'line': 46,
            'reference_line': 54,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}soft-hyphen-rendering',
          },
          {
            'slug': 'stricter-android-entrypoint-intent-verification',
            'title':
                'Stricter Android `Intent` verification for app entrypoints',
            'line': 47,
            'reference_line': 55,
            'scope': 'flutter_series',
            'guide_url':
                '${_guideBase}stricter-android-entrypoint-intent-verification',
          },
          {
            'slug': 'viewport-fit-cover-safe-area',
            'title': 'Web `viewport-fit=cover` `SafeArea` support',
            'line': 48,
            'reference_line': 56,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}viewport-fit-cover-safe-area',
          },
          {
            'slug': 'widgetspan-rtl-bidi-order',
            'title': 'WidgetSpan order in right-to-left text',
            'line': 49,
            'reference_line': 57,
            'scope': 'flutter_series',
            'guide_url': '${_guideBase}widgetspan-rtl-bidi-order',
          },
        ],
      },
    },
    'limitations': [
      'The publisher groups these links by release series. Exact patch '
          'association and individual guide content require separate evidence.',
      'A package-specific entry applies to its named package release.',
      'An absent index entry leaves breaking change coverage unresolved.',
    ],
  },
);

const _migration350 = FlutterMigrationGuidance._(
  'sites/www/content/blog/whats-new-in-flutter-3-50/index.md',
  '0454236da63e1dd7fa52a06c8aa844591156011f3519a5dca282339caea7219d',
  {
    'flutter_version': '3.50.0',
    'published_on': '2026-11-11',
    'coverage': 'selected_reviewed_findings',
    'project_applicability': 'unverified',
    'findings': [
      {
        'id': 'flutter_3500_ignoring_semantics_removal',
        'category': 'required_compatibility',
        'summary':
            'Removes the deprecated ignoringSemantics property from '
            'IgnorePointer, AbsorbPointer, SliverIgnorePointer and their render '
            'objects. Review affected calls and expected accessibility behavior.',
        'heading': 'Deprecations and breaking changes',
        'line': 660,
      },
      {
        'id': 'flutter_3500_nullable_dry_baseline',
        'category': 'compatibility_fix',
        'summary':
            'RenderProxyBox and other users of RenderProxyBoxMixin now '
            'return null from computeDryBaseline when the child has no baseline.',
        'heading': 'Deprecations and breaking changes',
        'line': 663,
      },
      {
        'id': 'flutter_3500_swift_package_manager_warning',
        'category': 'deprecation',
        'summary':
            'Flutter CLI commands warn when Swift Package Manager is '
            'disabled. The announcement places removal of the opt-out and '
            'CocoaPods fallback in a future release.',
        'heading': 'Swift Package Manager transition',
        'line': 411,
      },
      {
        'id': 'flutter_3500_agp_new_dsl_opt_in',
        'category': 'optional_modernization',
        'summary':
            'Android apps can opt into the AGP 9 DSL when all project '
            'plugins support built-in Kotlin.',
        'heading': 'AGP 9 new DSL support',
        'line': 505,
      },
      {
        'id': 'flutter_3500_legacy_js_interop_audit',
        'category': 'optional_modernization',
        'summary':
            'The --no-deprecated-js-interop flag checks web builds, runs '
            'and Chrome tests for dependencies on deprecated JS interop libraries.',
        'heading': 'Auditing legacy JS interop on web',
        'line': 132,
      },
    ],
    'limitations': [
      'The announcement adds reviewed findings beyond the breaking change '
          'index. Review additional release notes and migration guides for '
          'complete source coverage.',
    ],
  },
);
