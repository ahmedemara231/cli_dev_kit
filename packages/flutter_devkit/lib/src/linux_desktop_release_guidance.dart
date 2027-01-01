import 'flutter_guidance_data.dart' show flutter3502Revision;

/// Reviewed stock Linux application template requirements.
final class LinuxDesktopReleaseGuidance {
  const LinuxDesktopReleaseGuidance._(this.version, this.revision, this.sha256);

  final String version;
  final String revision;
  final String sha256;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/flutter/$revision/packages/flutter_tools/templates/app/linux.tmpl/CMakeLists.txt.tmpl',
  );

  static LinuxDesktopReleaseGuidance? forVersion(String version) =>
      _catalog[version];

  Map<String, Object?> report() => {
    'platforms': ['linux'],
    'flutter_version': version,
    'classification': 'toolchain',
    'runtime_status': 'pending',
    'scope': 'stock_app_template',
    'checks': [
      {'id': 'cmake', 'minimum_version': '3.13'},
      {'id': 'cxx', 'standard': 14},
      {'id': 'gtk', 'pkg_config_module': 'gtk+-3.0'},
    ],
    'limitations': [
      'The requirements describe the stock Flutter Linux application template.',
      'Existing projects can customize their CMake and native dependencies.',
      'Installed tools, effective project declarations, and builds '
          'require separate verification.',
    ],
  };
}

const _digest347 =
    'ea80f743a28319b4e2b1085f07fedc696bf47398239a6707d6f1ba8aed8d2309';
const _digest350 =
    'fcb080b97e29179ba6b5a2149bad4e0fb1e7a4a618372597e69290683a8d1a71';

const _catalog = {
  '3.47.7': LinuxDesktopReleaseGuidance._(
    '3.47.7',
    'abaf9c523780a608bd46686fd5e53740a07077f8',
    _digest347,
  ),
  '3.47.8': LinuxDesktopReleaseGuidance._(
    '3.47.8',
    '737ba8f885dc774b53b442759999a312c9461e4e',
    _digest347,
  ),
  '3.47.9': LinuxDesktopReleaseGuidance._(
    '3.47.9',
    'c197ca5199e9ee5661e865596c9c07294dfab51c',
    _digest347,
  ),
  '3.50.0': LinuxDesktopReleaseGuidance._(
    '3.50.0',
    'ab2912035e160d9cad6306df307576da6128ebdb',
    _digest350,
  ),
  '3.50.1': LinuxDesktopReleaseGuidance._(
    '3.50.1',
    'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
    _digest350,
  ),
  '3.50.2': LinuxDesktopReleaseGuidance._(
    '3.50.2',
    flutter3502Revision,
    _digest350,
  ),
};
