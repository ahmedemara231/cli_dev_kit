import 'dart:convert';
import 'dart:io';

import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  const definition = '''
generators:
  model:
    output: lib
    naming: '{{name}}.dart'
    content: 'class {{class_name}}Custom {}'
    compatible_profiles: [minimal, team-app]
    required_platforms: [web, linux]
''';
  const make = ['make', 'model', 'book'];
  late Directory root;
  File file(String name) => File(p.join(root.path, name));
  void platform(String name) => Directory(p.join(root.path, name)).createSync();
  void configure(String profile) => file('devkit.yaml')
      .writeAsStringSync('schema_version: 1\nprofile: $profile\n$definition');

  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  setUp(() => root = Directory.systemTemp.createTempSync('devkit-compat-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<Map<String, dynamic>> run(
    List<String> args, [
    int expected = 0,
  ]) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final code = await DevKitCli(
      stdout: output,
      stderr: errors,
    ).run(['--project', root.path, '--json', '--offline', '--no-ai', ...args]);
    expect(errors.toString(), isEmpty);
    expect(code, expected, reason: '$args\n$output');
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], expected);
    return report;
  }

  void checkEvidence(Map data, bool profileCompatible, List<String> missing) {
    expect(data['compatible_profiles'], ['minimal', 'team-app']);
    expect(data['profile_compatible'], profileCompatible);
    expect(data['required_platforms'], ['linux', 'web']);
    expect(data['missing_platforms'], missing);
  }

  Future<void> checkAvailability({
    bool profileCompatible = true,
    List<String> missing = const [],
    String origin = 'project',
  }) async {
    final before = snapshot();
    final ready = profileCompatible && missing.isEmpty;
    for (final group in ['make', 'generator']) {
      final list = await run([group, 'list']);
      expect(
        list['data']['types'],
        ready ? contains('model') : isNot(contains('model')),
      );
    }
    for (final action in ['inspect', 'validate']) {
      final result = await run(['generator', action, 'model'], ready ? 0 : 4);
      final data = result['data'] as Map;
      expect(data['origin'], origin);
      checkEvidence(data, profileCompatible, missing);
    }
    await run([...make, '--dry-run'], ready ? 0 : 2);
    expect(snapshot(), before);
    await run(make, ready ? 0 : 2);
    if (ready) {
      expect(
        file(p.join('lib', 'book.dart')).readAsStringSync().trim(),
        'class BookCustom {}',
      );
    } else {
      expect(snapshot(), before);
    }
  }

  test(
    'create captures constraints deterministically for import review',
    () async {
      await run(['init']);
      file('badge.txt').writeAsStringSync('class {{class_name}}Badge {}');
      const command = [
        'generator',
        'create',
        'badge',
        'badge.json',
        '--template',
        'badge.txt',
        '--output',
        'lib',
        '--naming',
        '{{name}}.dart',
        '--require-platform',
        'web',
        '--require-platform',
        'linux',
        '--compatible-profile',
        'team-app',
        '--compatible-profile',
        'minimal',
      ];
      final before = snapshot();
      await run([...command, '--compatible-profile', 'minimal'], 2);
      await run([...command, '--require-platform', '../other'], 2);
      final preview = await run([...command, '--dry-run']);
      expect(snapshot(), before);
      final result = await run(command);
      expect(result['data']['sha256'], preview['data']['sha256']);
      final review = await run([
        'generator',
        'import',
        'badge.json',
        '--dry-run',
      ]);
      checkEvidence(review['data'] as Map, true, ['linux', 'web']);
    },
  );

  test('a shadowed built-in stays hidden until all platforms exist', () async {
    configure('minimal');
    await checkAvailability(missing: ['linux', 'web']);
    platform('web');
    await checkAvailability(missing: ['linux']);
    platform('linux');
    await checkAvailability();
  });

  test('an unlisted profile is refused even with both platforms', () async {
    configure('team-app-extra');
    platform('web');
    platform('linux');
    await checkAvailability(profileCompatible: false);
  });

  test(
    'a pinned profile supplies the generator and its restrictions',
    () async {
      await run(['init']);
      file('profile.yaml').writeAsStringSync(
        'schema_version: 1\nid: team-app\nversion: 1.0.0\n$definition',
      );
      await run(['profile', 'import', 'profile.yaml']);
      file('devkit.yaml').writeAsStringSync(
        'schema_version: 1\nprofile: team-app\nprofile_version: 1.0.0\n',
      );
      platform('linux');
      await checkAvailability(origin: 'catalog', missing: ['web']);
      platform('web');
      await checkAvailability(origin: 'catalog');
    },
  );

  test(
    'import preview reports both unmet constraints without writing',
    () async {
      file('devkit.yaml')
          .writeAsStringSync('schema_version: 1\nprofile: other\n');
      file('draft.yaml').writeAsStringSync('schema_version: 1\n$definition');
      platform('web');
      final before = snapshot();
      final review = await run([
        'generator',
        'import',
        'draft.yaml',
        '--dry-run',
      ]);
      checkEvidence(review['data'] as Map, false, ['linux']);
      expect(snapshot(), before);
    },
  );
}
