import 'flutter_guidance_data.dart' show flutter3502Revision;

/// Reviewed Xcode version policy from exact stable Flutter revisions.
final class XcodeReleaseGuidance {
  const XcodeReleaseGuidance._(this.version, this.revision, this.sha256);

  final String version;
  final String revision;
  final String sha256;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/flutter/$revision/packages/flutter_tools/lib/src/macos/xcode.dart',
  );

  static XcodeReleaseGuidance? forVersion(String version) => _catalog[version];

  Map<String, Object?> report() => {
    'platforms': ['ios', 'macos'],
    'flutter_version': version,
    'classification': 'toolchain',
    'runtime_status': 'pending',
    'checks': [
      {
        'id': 'xcode',
        // The reviewed sources use major-only comparisons for both thresholds.
        'enforced_minimum': '15',
        'recommended_version': '16',
      },
    ],
    'limitations': [
      'The recommended Xcode version is a Flutter doctor warning threshold.',
      'Installed Xcode, effective Apple SDKs, signing, and native builds '
          'require separate verification.',
    ],
  };
}

const _digest347 =
    'cc2ff95267a71c4552bf71ae7e94f021fe848e4ad0ea5164ae675dd48f285070';
const _digest350 =
    '28fc9a6b5882e48a104e05e3861e27d8d1ce465513ad7852d9400e86d5e28ee4';

const _catalog = {
  '3.47.7': XcodeReleaseGuidance._(
    '3.47.7',
    'abaf9c523780a608bd46686fd5e53740a07077f8',
    _digest347,
  ),
  '3.47.8': XcodeReleaseGuidance._(
    '3.47.8',
    '737ba8f885dc774b53b442759999a312c9461e4e',
    _digest347,
  ),
  '3.47.9': XcodeReleaseGuidance._(
    '3.47.9',
    'c197ca5199e9ee5661e865596c9c07294dfab51c',
    _digest347,
  ),
  '3.50.0': XcodeReleaseGuidance._(
    '3.50.0',
    'ab2912035e160d9cad6306df307576da6128ebdb',
    _digest350,
  ),
  '3.50.1': XcodeReleaseGuidance._(
    '3.50.1',
    'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
    _digest350,
  ),
  '3.50.2': XcodeReleaseGuidance._('3.50.2', flutter3502Revision, _digest350),
};
