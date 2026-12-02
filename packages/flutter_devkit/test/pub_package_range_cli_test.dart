import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/cli.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _package = 'range_fixture';
const _baseline = '1.2.3-alpha.2';
const _retracted = '1.2.3-alpha.10';
const _build = '1.2.3+2';
const _target = '1.2.3+10';
const _retrievedAt = '2026-12-02T04:30:00.000Z';

void main() {
  late Directory root;
  late List<int> listing;
  const classifiedText = 'Publisher fixture text';

  setUp(() {
    root = Directory.systemTemp.createTempSync('devkit-pub-range-');
    addTearDown(() => root.deleteSync(recursive: true));
    final archive = _archive('## $_build\n- Breaking: $classifiedText\n');
    final archiveDigest = sha256.convert(archive).toString();
    listing = _listing(_package, [
      _release(_package, '1.2.4'),
      _release(_package, _target, digest: 'a' * 64),
      _release(_package, _retracted, digest: 'b' * 64, retracted: true),
      _release(_package, _build, digest: archiveDigest),
      _release(_package, _baseline),
      _release(_package, '1.2.3-alpha.1'),
    ]);
    _writeCache(root, 'listing.json', _package, _baseline, listing);
    _writeArchive(root, 'build.json', _package, _build, archive);
    _writeArchive(
      root,
      'target.json',
      _package,
      _target,
      _archive('## $_target\n- Deprecated: $classifiedText\n'),
    );
    _writeArchive(root, 'other.json', 'other_fixture', _build, archive);
  });

  List<String> interval({String from = _baseline, String to = _target}) => [
    '--from',
    from,
    '--to',
    to,
  ];

  Future<Map<String, dynamic>> run(List<String> options, int expected) async {
    final before = {
      for (final file in root.listSync().whereType<File>())
        p.basename(file.path): file.readAsBytesSync(),
    };
    final out = StringBuffer();
    final errors = StringBuffer();
    var httpRequested = false;
    final code = await HttpOverrides.runZoned(
      () => DevKitCli(stdout: out, stderr: errors).run([
        '--project',
        root.path,
        '--json',
        '--offline',
        'upgrade',
        'package-releases',
        'listing.json',
        ...options,
      ]),
      createHttpClient: (_) {
        httpRequested = true;
        throw StateError('Unexpected HTTP client');
      },
    );
    expect(httpRequested, isFalse);
    expect(
      root.listSync().map((entry) => p.basename(entry.path)),
      unorderedEquals(before.keys),
    );
    for (final entry in before.entries) {
      expect(
        File(p.join(root.path, entry.key)).readAsBytesSync(),
        entry.value,
        reason: entry.key,
      );
    }
    expect(code, expected, reason: '$out\n$errors');
    expect(errors.toString(), isEmpty);
    expect(out.toString(), isNot(contains(classifiedText)));
    return (jsonDecode(out.toString()) as Map<String, dynamic>)['data']
        as Map<String, dynamic>;
  }

  test(
    'reports the inclusive cached interval and per-release archive gaps',
    () async {
      final report = await run([
        ...interval(),
        '--guidance',
        'target.json',
        '--guidance',
        'build.json',
      ], 4);
      expect(report, containsPair('path', 'listing.json'));
      expect(report, containsPair('status', 'partial'));
      expect(report, containsPair('registry', 'pub.dev'));
      expect(report, containsPair('package', _package));
      expect(report, containsPair('from', _baseline));
      expect(report, containsPair('to', _target));
      expect(report, containsPair('retrieved_at', _retrievedAt));
      expect(report['source'], {
        'url': _metadataUrl(_package),
        'sha256': sha256.convert(listing).toString(),
      });

      final releases = (report['releases'] as List).cast<Map>();
      expect(releases.map((row) => row['version']), [
        _baseline,
        _retracted,
        _build,
        _target,
      ]);
      expect(releases.map((row) => row['role']), [
        'baseline',
        'intervening',
        'intervening',
        'target',
      ]);
      expect(
        releases.map((row) => row['metadata_status']),
        everyElement('available'),
      );
      expect(releases.map((row) => row['retraction_status']), [
        'not_retracted',
        'retracted',
        'not_retracted',
        'not_retracted',
      ]);
      expect(releases.map((row) => row['archive_status']), [
        'metadata_unavailable',
        'missing',
        'verified_against_metadata',
        'metadata_mismatch',
      ]);
      expect(releases.last['changelog_status'], isNull);
      expect(releases.last['changelog'], isNull);
    },
  );

  test(
    'reports an exact singleton with classified changelog evidence',
    () async {
      final report = await run([
        ...interval(from: _build, to: _build),
        '--guidance',
        'build.json',
      ], 0);
      expect(report['status'], 'available');
      final row = (report['releases'] as List).single as Map;
      expect(row['version'], _build);
      expect(row['role'], 'target');
      expect(row['archive_status'], 'verified_against_metadata');
      expect(row['changelog_status'], 'available');
      expect((row['changelog'] as Map)['exact_section'], {
        'status': 'section_found',
        'section_line': 1,
        'explicit_findings': [
          {'line': 2, 'category': 'required_compatibility'},
        ],
        'unclassified_lines_observed': 0,
      });
    },
  );

  test('rejects missing, absent, and reversed exact endpoints', () async {
    await run(['--to', _target], 2);
    await run(['--from', _baseline], 2);
    await run(interval(from: '1.2.3-alpha.3'), 2);
    await run(interval(to: '1.2.3+9'), 2);
    await run(interval(from: _target, to: _baseline), 2);
  });

  test('rejects duplicate archives and archives for another package', () async {
    File(p.join(root.path, 'build.json'))
        .copySync(p.join(root.path, 'alias.json'));
    await run([
      ...interval(),
      '--guidance',
      'alias.json',
      '--guidance',
      'build.json',
    ], 2);
    await run([...interval(), '--guidance', 'other.json'], 2);
  });

  test('keeps duplicate and invalid registry rows visible', () async {
    final invalid = _release(_package, _build)
      ..['archive_url'] = 'https://example.invalid/hidden-origin';
    final bytes = _listing(_package, [
      _release(_package, _baseline),
      _release(_package, _retracted),
      _release(_package, _retracted),
      invalid,
      _release(_package, _target),
      _release(_package, '${'9' * 40}.0.0'),
    ]);
    _writeCache(root, 'listing.json', _package, _baseline, bytes);
    final report = await run(interval(), 4);
    expect(report['invalid_metadata_records'], 1);
    final releases = (report['releases'] as List).cast<Map>();
    expect(releases.map((row) => row['metadata_status']), [
      'available',
      'duplicate',
      'invalid',
      'available',
    ]);
    expect(jsonEncode(report), isNot(contains('hidden-origin')));
  });

  test('rejects an interval beyond the bounded version count', () async {
    final bytes = _listing(_package, [
      for (var patch = 0; patch <= 1024; patch++)
        _release(_package, '1.0.$patch'),
    ]);
    _writeCache(root, 'listing.json', _package, '1.0.0', bytes);
    await run(interval(from: '1.0.0', to: '1.0.1024'), 2);
  });
}

String _metadataUrl(String package) => 'https://pub.dev/api/packages/$package';

String _archiveUrl(String package, String version) =>
    'https://pub.dev/api/archives/$package-${Uri.encodeComponent(version)}.tar.gz';

Map<String, Object?> _release(
  String package,
  String version, {
  String? digest,
  bool retracted = false,
}) => {
  'version': version,
  'pubspec': {'name': package, 'version': version},
  'archive_url': _archiveUrl(package, version),
  if (digest != null) 'archive_sha256': digest,
  if (retracted) 'retracted': true,
};

List<int> _listing(String package, List<Map<String, Object?>> versions) =>
    utf8.encode(jsonEncode({'name': package, 'versions': versions}));

Map<String, String> _source(String url, List<int> bytes) => {
  'url': url,
  'sha256': sha256.convert(bytes).toString(),
  'base64': base64.encode(bytes),
};

void _writeCache(
  Directory root,
  String path,
  String package,
  String version,
  List<int> listing, {
  List<int>? archive,
}) {
  File(p.join(root.path, path)).writeAsStringSync(
    jsonEncode({
      'schema_version': 1,
      'kind': 'sdk_release_guidance',
      'sdk': '${archive == null ? 'pub-package' : 'pub-archive'}:$package',
      'version': version,
      'retrieved_at': _retrievedAt,
      'pub_version_metadata': _source(_metadataUrl(package), listing),
      if (archive != null)
        'pub_package_archive': _source(_archiveUrl(package, version), archive),
    }),
  );
}

void _writeArchive(
  Directory root,
  String path,
  String package,
  String version,
  List<int> archive,
) {
  final listing = _listing(package, [
    _release(package, version, digest: sha256.convert(archive).toString()),
  ]);
  _writeCache(root, path, package, version, listing, archive: archive);
}

List<int> _archive(String changelog) {
  final bytes = utf8.encode(changelog);
  final header = List.filled(512, 0);
  void write(int start, String text) =>
      header.setAll(start, ascii.encode(text));

  write(0, 'CHANGELOG.md');
  write(100, '0000644\x00');
  write(108, '0000000\x00');
  write(116, '0000000\x00');
  write(124, '${bytes.length.toRadixString(8).padLeft(11, '0')}\x00');
  write(136, '00000000000\x00');
  write(148, '        ');
  write(156, '0');
  write(257, 'ustar\x0000');
  final checksum = header.fold(0, (total, byte) => total + byte);
  write(148, '${checksum.toRadixString(8).padLeft(6, '0')}\x00 ');
  final padding = (512 - bytes.length % 512) % 512;
  return gzip.encode([...header, ...bytes, ...List.filled(padding + 1024, 0)]);
}
