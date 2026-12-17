import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/linux_desktop_assessment.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _path = 'linux/CMakeLists.txt';
const _capturedSource = <String, Object?>{
  'authenticity': 'verified_pinned_source',
  'checks': [
    {'id': 'cmake', 'minimum_version': '3.13'},
    {'id': 'cxx', 'standard': 14},
    {'id': 'gtk', 'pkg_config_module': 'gtk+-3.0'},
  ],
};

void main() {
  late Project project;
  late File cmake;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('devkit-linux-cmake-');
    addTearDown(() => root.deleteSync(recursive: true));
    project = Project.find(path: root.path);
    cmake = File(p.join(root.path, 'linux', 'CMakeLists.txt'));
  });

  Map<String, Object?> assess({String pathStatus = 'present'}) {
    final result = HttpOverrides.runZoned(
      () => flutterLinuxDesktopAssessment(
        project,
        pathStatus: pathStatus,
        capturedSource: _capturedSource,
      ),
      createHttpClient: (_) => throw StateError('Unexpected HTTP client'),
    );
    expect(result['id'], 'linux_desktop_toolchain');
    expect(result['status'], 'policy_captured');
    expect(result['cmake_declaration'], pathStatus);
    expect(result['captured_source'], _capturedSource);
    expect(result['runtime_status'], 'pending');
    expect(result['verification'], {
      'installed_cmake': 'pending',
      'installed_cxx': 'pending',
      'installed_gtk': 'pending',
      'effective_project_requirements': 'pending',
      'native_builds': 'pending',
    });
    final declarations = result['project_declarations'] as Map<String, Object?>;
    expect(declarations['path'], _path);
    return declarations;
  }

  void write(List<int> bytes) {
    cmake.parent.createSync(recursive: true);
    cmake.writeAsBytesSync(bytes);
  }

  Map<String, Object?> observe(String source) {
    final bytes = utf8.encode(source);
    write(bytes);
    final declarations = assess();
    expect(declarations['status'], 'observed');
    expect(declarations['sha256'], sha256.convert(bytes).toString());
    expect(cmake.readAsBytesSync(), bytes);
    return declarations;
  }

  test('matches literal stock declarations and ignores decoy commands', () {
    final declarations = observe(r'''
# cmake_minimum_required(VERSION 2.8)
#[=[
pkg_check_modules(GTK REQUIRED gtk4)
]=]
message("target_compile_features(app PRIVATE cxx_std_98)")
message([=[cmake_minimum_required(VERSION 2.8)]=])
CMAKE_MINIMUM_REQUIRED(
  VERSION 3.13...3.25
)
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_14)
endfunction()
pkg_check_modules(GTK REQUIRED IMPORTED_TARGET gtk+-3.0)
''');
    expect(declarations['cmake'], {
      'status': 'declared',
      'minimum': '3.13',
      'line': 7,
      'reviewed_minimum': '3.13',
      'comparison_status': 'meets_reviewed_requirement',
    });
    expect(declarations['cxx'], {
      'status': 'declared',
      'standard': 14,
      'line': 11,
      'reviewed_standard': 14,
      'comparison_status': 'meets_reviewed_requirement',
    });
    expect(declarations['gtk'], {
      'status': 'declared',
      'uses_reviewed_module': true,
      'line': 13,
      'reviewed_module': 'gtk+-3.0',
      'comparison_status': 'meets_reviewed_requirement',
    });
  });

  test('compares numeric CMake revisions and ordered C++ standards', () {
    final declarations = observe('''
cmake_minimum_required(VERSION 3.9)
set(CMAKE_CXX_STANDARD 98)
pkg_check_modules(GTK REQUIRED IMPORTED_TARGET gtk4)
''');
    expect(declarations['cmake'], {
      'status': 'declared',
      'minimum': '3.9',
      'line': 1,
      'reviewed_minimum': '3.13',
      'comparison_status': 'below_reviewed_requirement',
    });
    expect(declarations['cxx'], {
      'status': 'declared',
      'standard': 98,
      'line': 2,
      'reviewed_standard': 14,
      'comparison_status': 'below_reviewed_requirement',
    });
    expect(declarations['gtk'], {
      'status': 'declared',
      'uses_reviewed_module': false,
      'line': 3,
      'reviewed_module': 'gtk+-3.0',
      'comparison_status': 'differs_from_reviewed_requirement',
    });
  });

  test('keeps dynamic, competing and absent declarations unresolved', () {
    final declarations = observe(r'''
cmake_minimum_required(VERSION ${PRIVATE_MINIMUM})
target_compile_features(app PRIVATE cxx_std_14)
target_compile_features(app PRIVATE cxx_std_17)
# pkg_check_modules(GTK REQUIRED gtk+-3.0)
''');
    for (final (key, status, value) in [
      ('cmake', 'unresolved', 'minimum'),
      ('cxx', 'ambiguous', 'standard'),
      ('gtk', 'not_declared', 'uses_reviewed_module'),
    ]) {
      final declaration = declarations[key] as Map;
      expect(declaration['status'], status);
      expect(declaration['comparison_status'], 'unverified');
      expect(declaration, isNot(contains(value)));
    }
    expect(jsonEncode(declarations), isNot(contains('PRIVATE_MINIMUM')));
  });

  test('preserves absence and rejects invalid or oversized documents', () {
    expect(assess(pathStatus: 'absent')['status'], 'absent');
    expect(cmake.parent.existsSync(), isFalse);
    for (final (bytes, wasRead) in [
      ([0xff, 0xfe], true),
      (List.filled(256 * 1024 + 1, 0x20), false),
    ]) {
      write(bytes);
      final declarations = assess();
      expect(declarations, {
        'path': _path,
        'status': 'unavailable',
        if (wasRead) 'sha256': sha256.convert(bytes).toString(),
      });
      expect(cmake.readAsBytesSync(), bytes);
    }
  });

  test('does not read a CMake file linked outside the project', () {
    final outside = Directory.systemTemp.createTempSync('devkit-cmake-linked-');
    addTearDown(() => outside.deleteSync(recursive: true));
    final target = File(p.join(outside.path, 'CMakeLists.txt'));
    const source = 'cmake_minimum_required(VERSION 3.13)\n';
    target.writeAsStringSync(source);
    cmake.parent.createSync();
    final link = Link(cmake.path)..createSync(target.path);

    final declarations = assess();
    expect(declarations['status'], 'unavailable');
    expect(declarations, isNot(contains('sha256')));
    expect(link.targetSync(), target.path);
    expect(target.readAsStringSync(), source);
  }, skip: Platform.isWindows);
}
