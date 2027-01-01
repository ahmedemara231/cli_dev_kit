import 'flutter_guidance_data.dart' show flutter3502Revision;

typedef _AndroidVersionPolicy = ({
  String gradleMinimum,
  String gradleWarning,
  String agpMinimum,
  String agpWarning,
  int? agpFirstUnsupportedMajor,
  String kgpMinimum,
  String kgpWarning,
  bool skipsBuiltInKotlin,
});

/// Reviewed Android build tool policy from exact stable Flutter revisions.
final class AndroidReleaseGuidance {
  const AndroidReleaseGuidance._(
    this.version,
    this.revision,
    this.sha256,
    this._policy,
  );

  final String version;
  final String revision;
  final String sha256;
  final _AndroidVersionPolicy _policy;

  String get gradleMinimum => _policy.gradleMinimum;
  String get gradleWarning => _policy.gradleWarning;
  String get agpMinimum => _policy.agpMinimum;
  String get agpWarning => _policy.agpWarning;
  String get kgpMinimum => _policy.kgpMinimum;
  String get kgpWarning => _policy.kgpWarning;
  bool get skipsBuiltInKotlin => _policy.skipsBuiltInKotlin;
  int? get agpFirstUnsupportedMajor => _policy.agpFirstUnsupportedMajor;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/flutter/$revision/packages/flutter_tools/gradle/src/main/'
        'kotlin/DependencyVersionChecker.kt',
  );

  /// Returns guidance only for the requested, independently reviewed release.
  static AndroidReleaseGuidance? forVersion(String version) =>
      _catalog[version];

  /// Source policy for checks that require a resolved Gradle runtime.
  List<Map<String, Object?>> get runtimeChecks => [
    {
      'id': 'java',
      'enforced_minimum': '17',
      'warning_threshold': '17',
      'observed_at': 'gradle_jvm',
    },
    {
      'id': 'kgp',
      'enforced_minimum': _policy.kgpMinimum,
      'warning_threshold': _policy.kgpWarning,
      'applicability': _policy.skipsBuiltInKotlin
          ? 'when_detected_and_agp_built_in_kotlin_inactive'
          : 'when_detected',
    },
  ];

  Map<String, Object?> report() => {
    'platform': 'android',
    'flutter_version': version,
    'classification': 'toolchain',
    'runtime_status': 'pending',
    'checks': [
      {
        'id': 'gradle',
        'enforced_minimum': gradleMinimum,
        'warning_threshold': gradleWarning,
      },
      {
        'id': 'agp',
        'enforced_minimum': agpMinimum,
        'warning_threshold': agpWarning,
        if (agpFirstUnsupportedMajor case final major?)
          'first_unsupported_major': major,
      },
      ...runtimeChecks,
    ],
    'limitations': [
      'Java thresholds use the JVM running Gradle. The minimum and warning '
          'threshold are equal in these reviewed releases.',
      'KGP thresholds apply to a detected external Kotlin Gradle Plugin, '
          'subject to the reported built-in Kotlin rule.',
      'The effective Gradle JVM, Kotlin plugin and built-in Kotlin settings, '
          'Android SDK and builds require separate verification.',
    ],
  };
}

const _policy347 = (
  gradleMinimum: '8.14.0',
  gradleWarning: '9.1.0',
  agpMinimum: '8.11.1',
  agpWarning: '9.0.1',
  agpFirstUnsupportedMajor: null,
  kgpMinimum: '2.2.20',
  kgpWarning: '2.3.20',
  skipsBuiltInKotlin: false,
);
const _policy350 = (
  gradleMinimum: '9.3.1',
  gradleWarning: '9.5.0',
  agpMinimum: '9.1.1',
  agpWarning: '9.3.1',
  agpFirstUnsupportedMajor: 10,
  kgpMinimum: '2.4.10',
  kgpWarning: '2.4.20',
  skipsBuiltInKotlin: true,
);
const _digest347 =
    '573148ac80642432e1c84a7874efdea6a827fcaa8dd34de01e61ab4a6be309ef';

const _digest350Patch =
    'b70917a9f8446200b341f3cb5da043532ac53ea5a8e7ec4e1abed47ce8972fde';

const _catalog = {
  '3.47.7': AndroidReleaseGuidance._(
    '3.47.7',
    'abaf9c523780a608bd46686fd5e53740a07077f8',
    _digest347,
    _policy347,
  ),
  '3.47.8': AndroidReleaseGuidance._(
    '3.47.8',
    '737ba8f885dc774b53b442759999a312c9461e4e',
    _digest347,
    _policy347,
  ),
  '3.47.9': AndroidReleaseGuidance._(
    '3.47.9',
    'c197ca5199e9ee5661e865596c9c07294dfab51c',
    _digest347,
    _policy347,
  ),
  '3.50.0': AndroidReleaseGuidance._(
    '3.50.0',
    'ab2912035e160d9cad6306df307576da6128ebdb',
    'c5c93a43f7ae5bc21226d782267cabeb20eb60bc921d8c9da5de45e13fce0226',
    _policy350,
  ),
  '3.50.1': AndroidReleaseGuidance._(
    '3.50.1',
    'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
    _digest350Patch,
    _policy350,
  ),
  '3.50.2': AndroidReleaseGuidance._(
    '3.50.2',
    flutter3502Revision,
    _digest350Patch,
    _policy350,
  ),
};
