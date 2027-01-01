import 'flutter_guidance_data.dart' show flutter3502Revision;

/// Reviewed CocoaPods version policy from exact stable Flutter revisions.
final class CocoaPodsReleaseGuidance {
  const CocoaPodsReleaseGuidance._(this.version, this.revision, this.sha256);

  final String version;
  final String revision;
  final String sha256;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/flutter/$revision/packages/flutter_tools/lib/src/macos/cocoapods.dart',
  );

  static CocoaPodsReleaseGuidance? forVersion(String version) =>
      _catalog[version];

  Map<String, Object?> report() => {
    'platforms': ['ios', 'macos'],
    'flutter_version': version,
    'classification': 'toolchain',
    'runtime_status': 'pending',
    'project_applicability': 'unverified',
    'checks': [
      {
        'id': 'cocoapods',
        'enforced_minimum': '1.10.0',
        'recommended_version': '1.16.2',
      },
    ],
    'limitations': [
      'Flutter checks these thresholds before a needed pod install. It skips '
          'pod install below the minimum and warns below the recommendation.',
      'Actual CocoaPods use, installed version, dependency resolution, and '
          'native builds require separate verification.',
    ],
  };
}

const _digest347 =
    'a5f3df4e62e4f04e70bc638b22f3057534c3910c6d56033bf9708270ef314d36';
const _digest350 =
    '6f729ca9aff76a02a7e52361ccc219bebb3404f5a46f14c6232eb0c799f3348e';

const _catalog = {
  '3.47.7': CocoaPodsReleaseGuidance._(
    '3.47.7',
    'abaf9c523780a608bd46686fd5e53740a07077f8',
    _digest347,
  ),
  '3.47.8': CocoaPodsReleaseGuidance._(
    '3.47.8',
    '737ba8f885dc774b53b442759999a312c9461e4e',
    _digest347,
  ),
  '3.47.9': CocoaPodsReleaseGuidance._(
    '3.47.9',
    'c197ca5199e9ee5661e865596c9c07294dfab51c',
    _digest347,
  ),
  '3.50.0': CocoaPodsReleaseGuidance._(
    '3.50.0',
    'ab2912035e160d9cad6306df307576da6128ebdb',
    _digest350,
  ),
  '3.50.1': CocoaPodsReleaseGuidance._(
    '3.50.1',
    'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
    _digest350,
  ),
  '3.50.2': CocoaPodsReleaseGuidance._(
    '3.50.2',
    flutter3502Revision,
    _digest350,
  ),
};
