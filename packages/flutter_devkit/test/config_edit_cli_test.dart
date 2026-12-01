import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(
    () => root = Directory.systemTemp.createTempSync('devkit-edit-config-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  File write(String relative, String contents) {
    final file = File(p.joinAll([root.path, ...relative.split('/')]));
    file.parent.createSync(recursive: true);
    return file..writeAsStringSync(contents);
  }

  Map<String, String?> snapshot() => {
    for (final entry in root.listSync(recursive: true, followLinks: false))
      p.relative(entry.path, from: root.path): entry is File
          ? base64Encode(entry.readAsBytesSync())
          : null,
  };

  Future<Map<String, dynamic>> run(List<String> arguments, int code) async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final exit = await DevKitCli(stdout: output, stderr: errors).run([
      '--project',
      root.path,
      '--json',
      '--offline',
      '--no-ai',
      ...arguments,
    ]);
    expect(errors.toString(), isEmpty);
    expect(exit, code, reason: output.toString());
    final report = jsonDecode(output.toString()) as Map<String, dynamic>;
    expect(report['exit_code'], code);
    return report;
  }

  Future<Map<String, dynamic>> edit(
    String path, {
    int code = 0,
    bool preview = true,
  }) => run(['config', 'edit', '--from', path, if (preview) '--dry-run'], code);

  const activePath = 'devkit.yaml';
  const candidatePath = 'draft options/updated configuration.yaml';
  const minimal = 'schema_version: 1\nprofile: minimal\n';

  test('reports exact byte digests and never applies a preview', () async {
    const baseline =
        'schema_version: 1\r\nprofile: minimal\r\n'
        '# synthetic_baseline_comment\r\n';
    const replacement = '$minimal# synthetic_candidate_comment\n';
    final active = write(activePath, baseline);
    final candidate = write(candidatePath, replacement);
    final before = snapshot();
    final baselineDigest = sha256.convert(utf8.encode(baseline)).toString();
    final candidateDigest = sha256.convert(utf8.encode(replacement)).toString();

    final proposed = await edit(candidatePath);
    expect(proposed['data'], {
      'status': 'proposed',
      'dry_run': true,
      'path': activePath,
      'baseline_sha256': baselineDigest,
      'candidate_sha256': candidateDigest,
    });
    expect(
      jsonEncode(proposed),
      isNot(
        anyOf(
          contains('synthetic_baseline_comment'),
          contains('synthetic_candidate_comment'),
        ),
      ),
    );
    expect(
      (await edit(candidatePath, preview: false, code: 2))['status'],
      'invalid_input',
    );
    expect(snapshot(), before);

    candidate.writeAsBytesSync(active.readAsBytesSync());
    final identical = snapshot();
    final unchanged = await edit(candidatePath);
    expect(unchanged['data'], {
      'status': 'unchanged',
      'dry_run': true,
      'path': activePath,
      'baseline_sha256': baselineDigest,
      'candidate_sha256': baselineDigest,
    });
    expect(snapshot(), identical);
  });

  test('effective active protections refuse replacement regardless of case', () async {
    final active = write(activePath, minimal);
    write('profile.yaml', '''
schema_version: 1
id: protected-profile
version: 1.0.0
protected_paths: [DevKit.YAML]
''');
    await run(['profile', 'import', 'profile.yaml'], 0);
    const pinned =
        'schema_version: 1\nprofile: protected-profile\nprofile_version: 1.0.0\n';
    active.writeAsStringSync(pinned);
    final candidate = write(candidatePath, minimal);
    final protected = snapshot();
    final refused = await edit(candidatePath, code: 2);
    expect(refused['message'], contains('protected'));
    expect(snapshot(), protected);

    candidate.writeAsStringSync(pinned);
    final identical = snapshot();
    expect((await edit(candidatePath))['data']['status'], 'unchanged');
    expect(snapshot(), identical);

    active.writeAsStringSync(minimal);
    candidate.writeAsStringSync('${minimal}protected_paths: [devkit.yaml]\n');
    final addsProtection = snapshot();
    expect((await edit(candidatePath))['data']['status'], 'proposed');
    expect(snapshot(), addsProtection);
  });

  test(
    'invalid or unsafe inputs leave the active configuration untouched',
    () async {
      const marker = 'synthetic_unshared_config_text';
      final active = write(activePath, minimal);
      write('malformed.yaml', 'name: [$marker\n');
      write('incompatible.yaml', 'schema_version: 2\nprofile: minimal\n');
      write('invalid-settings.yaml', '${minimal}generators: $marker\n');
      final candidate = write(candidatePath, minimal);
      const linkedCandidate = '${marker}_link.yaml';
      if (!Platform.isWindows) {
        Link(p.join(root.path, linkedCandidate)).createSync(candidate.path);
      }
      final before = snapshot();
      for (final (path, status) in [
        ('malformed.yaml', 'invalid_yaml'),
        ('incompatible.yaml', 'invalid_input'),
        ('invalid-settings.yaml', 'invalid_input'),
        ('../$marker.yaml', 'invalid_input'),
        if (!Platform.isWindows) (linkedCandidate, 'invalid_input'),
      ]) {
        final refused = await edit(path, code: 2);
        expect(refused['status'], status);
        expect(jsonEncode(refused), isNot(contains(marker)));
        expect(snapshot(), before);
      }

      active.deleteSync();
      final withoutBaseline = snapshot();
      expect((await edit(candidatePath, code: 2))['status'], 'invalid_input');
      expect(snapshot(), withoutBaseline);
    },
  );
}
