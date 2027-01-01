import 'flutter_guidance_data.dart' show flutter3502Revision;

/// Reviewed Windows toolchain selection from exact stable Flutter revisions.
final class VisualStudioReleaseGuidance {
  const VisualStudioReleaseGuidance._(this.version, this.revision, this.sha256);

  final String version;
  final String revision;
  final String sha256;

  Uri get uri => Uri.https(
    'raw.githubusercontent.com',
    '/flutter/flutter/$revision/packages/flutter_tools/lib/src/windows/visual_studio.dart',
  );

  static VisualStudioReleaseGuidance? forVersion(String version) =>
      _catalog[version];

  Map<String, Object?> report() => {
    'platforms': ['windows'],
    'flutter_version': version,
    'classification': 'toolchain',
    'runtime_status': 'pending',
    'checks': [
      {
        'id': 'visual_studio',
        'enforced_minimum_major': 16,
        'accepted_workloads': [
          'Microsoft.VisualStudio.Workload.NativeDesktop',
          'Microsoft.VisualStudio.Workload.VCTools',
        ],
        'required_components': [
          'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
          'Microsoft.VisualStudio.Component.VC.CMake.Project',
        ],
        'cmake_generators': {
          '17': 'Visual Studio 17 2022',
          '18': 'Visual Studio 18 2026',
          'fallback': 'Visual Studio 16 2019',
        },
      },
      {'id': 'windows_sdk', 'detection': 'highest_installed_windows_10_sdk'},
    ],
    'limitations': [
      'Flutter accepts either workload with both required component IDs.',
      'The MSVC component follows the applicable Visual Studio toolset. '
          'The source does not enforce an exact MSVC or Windows SDK build number.',
      'The generator fallback does not establish future Visual Studio compatibility.',
      'Installed Visual Studio, Windows SDK, selected generator, and native '
          'builds require separate verification.',
    ],
  };
}

const _digest347 =
    '2edeca77dc9bace3712d03acb6fde98d2d3c5473df1f9d1e8d2b86fc2fdabad1';
const _digest350 =
    '96f73cbe29d791e3b7265305eff50c3cdada08784d7dd3f215c06eeb5a3b67f3';

const _catalog = {
  '3.47.7': VisualStudioReleaseGuidance._(
    '3.47.7',
    'abaf9c523780a608bd46686fd5e53740a07077f8',
    _digest347,
  ),
  '3.47.8': VisualStudioReleaseGuidance._(
    '3.47.8',
    '737ba8f885dc774b53b442759999a312c9461e4e',
    _digest347,
  ),
  '3.47.9': VisualStudioReleaseGuidance._(
    '3.47.9',
    'c197ca5199e9ee5661e865596c9c07294dfab51c',
    _digest347,
  ),
  '3.50.0': VisualStudioReleaseGuidance._(
    '3.50.0',
    'ab2912035e160d9cad6306df307576da6128ebdb',
    _digest350,
  ),
  '3.50.1': VisualStudioReleaseGuidance._(
    '3.50.1',
    'ae9b586f34a8443573f82ef57c3bf914a908cbf7',
    _digest350,
  ),
  '3.50.2': VisualStudioReleaseGuidance._(
    '3.50.2',
    flutter3502Revision,
    _digest350,
  ),
};
