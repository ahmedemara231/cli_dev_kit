import 'linux_cmake_declarations.dart';
import 'project.dart';

const _cxxStandards = [98, 11, 14, 17, 20, 23, 26];

/// Compares literal project declarations with the exact captured stock policy.
Map<String, Object?> flutterLinuxDesktopAssessment(
  Project project, {
  required String pathStatus,
  required Map<String, Object?> capturedSource,
}) {
  final policy = {
    for (final check in (capturedSource['checks'] as List).cast<Map>())
      check['id'] as String: check,
  };
  final cmakeMinimum = policy['cmake']!['minimum_version'] as String;
  final cxxStandard = policy['cxx']!['standard'] as int;
  final gtkModule = policy['gtk']!['pkg_config_module'] as String;
  final declarations = observeLinuxCmakeDeclarations(
    project,
    pathStatus: pathStatus,
    gtkModule: gtkModule,
  );
  if (declarations['status'] == 'observed') {
    final cmake = declarations['cmake'] as Map<String, Object?>;
    final cxx = declarations['cxx'] as Map<String, Object?>;
    final gtk = declarations['gtk'] as Map<String, Object?>;
    final cmakeObserved = cmake['minimum'] as String?;
    final cxxObserved = _cxxStandards.indexOf(cxx['standard'] as int? ?? 0);
    final cxxReviewed = _cxxStandards.indexOf(cxxStandard);
    declarations['cmake'] = {
      ...cmake,
      'reviewed_minimum': cmakeMinimum,
      'comparison_status': cmakeObserved == null
          ? 'unverified'
          : _minimumStatus(
              compareCmakeVersions(cmakeObserved, cmakeMinimum) >= 0,
            ),
    };
    declarations['cxx'] = {
      ...cxx,
      'reviewed_standard': cxxStandard,
      'comparison_status': cxxObserved < 0 || cxxReviewed < 0
          ? 'unverified'
          : _minimumStatus(cxxObserved >= cxxReviewed),
    };
    declarations['gtk'] = {
      ...gtk,
      'reviewed_module': gtkModule,
      'comparison_status': switch (gtk['uses_reviewed_module']) {
        true => 'meets_reviewed_requirement',
        false => 'differs_from_reviewed_requirement',
        _ => 'unverified',
      },
    };
  }
  return {
    'id': 'linux_desktop_toolchain',
    'classification': 'toolchain',
    'status': 'policy_captured',
    'platforms': ['linux'],
    'captured_source': capturedSource,
    'cmake_declaration': pathStatus,
    'project_declarations': declarations,
    'runtime_status': 'pending',
    'verification': const {
      'installed_cmake': 'pending',
      'installed_cxx': 'pending',
      'installed_gtk': 'pending',
      'effective_project_requirements': 'pending',
      'native_builds': 'pending',
    },
  };
}

String _minimumStatus(bool meets) =>
    meets ? 'meets_reviewed_requirement' : 'below_reviewed_requirement';
