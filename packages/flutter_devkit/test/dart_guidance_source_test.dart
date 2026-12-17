import 'dart:convert';

import 'package:flutter_devkit/src/dart_guidance_source.dart';
import 'package:test/test.dart';

const _revision = 'fa8c1270c374c1346931583a17c3b7f278d3822d';
const _versionRecord =
    '{\r\n'
    '  "date": "2026-11-04",\r\n'
    '  "version": "3.14.0",\r\n'
    '  "revision": "$_revision"\r\n'
    '}';

void main() {
  test('pins the official 3.14.0 archive record to its changelog commit', () {
    expect(
      dartStableVersionUri('3.14.0').toString(),
      'https://storage.googleapis.com/dart-archive/channels/stable/release/3.14.0/VERSION',
    );
    final metadata = parseDartStableVersionMetadata(
      utf8.encode(_versionRecord),
      '3.14.0',
    );

    expect(metadata.version, '3.14.0');
    expect(metadata.revision, _revision);
    expect(metadata.releasedOn, '2026-11-04');
    expect(
      metadata.changelogUri.toString(),
      'https://raw.githubusercontent.com/dart-lang/sdk/$_revision/CHANGELOG.md',
    );
  });

  test('requires an exact stable version in the URL and metadata', () {
    for (final version in [
      'latest',
      '03.14.0',
      '3.14.0-dev.0',
      '3.14.0+1',
      '3.14.0/../latest',
      '3.14.0?override=true',
      '3.14.0\n',
    ]) {
      expect(() => dartStableVersionUri(version), throwsFormatException);
      expect(
        () => parseDartStableVersionMetadata(
          utf8.encode(_versionRecord),
          version,
        ),
        throwsFormatException,
      );
    }
    expect(
      () =>
          parseDartStableVersionMetadata(utf8.encode(_versionRecord), '3.14.1'),
      throwsFormatException,
    );
  });

  test('requires a valid calendar date and normalizes a full hex revision', () {
    final raw = utf8.encode(
      _versionRecord
          .replaceFirst('2026-11-04', '2024-02-29')
          .replaceFirst(_revision, _revision.toUpperCase()),
    );
    final metadata = parseDartStableVersionMetadata(raw, '3.14.0');
    expect(metadata.releasedOn, '2024-02-29');
    expect(metadata.revision, _revision);
    for (final invalidRecord in [
      _versionRecord.replaceFirst('2026-11-04', '2026-02-29'),
      _versionRecord.replaceFirst('2026-11-04', '2026-13-04'),
      _versionRecord.replaceFirst('2026-11-04', '0000-11-04'),
      _versionRecord.replaceFirst('2026-11-04', '20261104'),
      _versionRecord.replaceFirst('2026-11-04', '2026-11-04T00:00:00Z'),
      _versionRecord.replaceFirst(_revision, _revision.substring(0, 39)),
      _versionRecord.replaceFirst(_revision, 'z${_revision.substring(1)}'),
      _versionRecord.replaceFirst(_revision, 'main/../README'),
    ]) {
      expect(
        () => parseDartStableVersionMetadata(
          utf8.encode(invalidRecord),
          '3.14.0',
        ),
        throwsFormatException,
        reason: invalidRecord,
      );
    }
  });

  test('bounds metadata and sanitizes decoding and schema errors', () {
    final record = utf8.encode(_versionRecord);
    final limit = [
      ...record,
      ...List.filled(maxDartVersionMetadataBytes - record.length, 32),
    ];
    expect(parseDartStableVersionMetadata(limit, '3.14.0').revision, _revision);
    for (final invalid in [
      [...limit, 32],
      [0xff, ...record],
      utf8.encode('not-json-marker'),
      utf8.encode('[]'),
      utf8.encode('{"version":"3.14.0","revision":3,"date":20261104}'),
    ]) {
      expect(
        () => parseDartStableVersionMetadata(invalid, '3.14.0'),
        throwsA(
          isA<FormatException>()
              .having((error) => error.source, 'source', isNull)
              .having(
                (error) => error.message,
                'message',
                'Invalid Dart stable VERSION metadata.',
              ),
        ),
      );
    }
  });
}
