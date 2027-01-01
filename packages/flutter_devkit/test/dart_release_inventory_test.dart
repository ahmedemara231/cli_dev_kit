import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_devkit/src/dart_release_inventory.dart';
import 'package:flutter_devkit/src/project.dart';
import 'package:test/test.dart';

const _officialUrl =
    'https://storage.googleapis.com/storage/v1/b/dart-archive/o'
    '?prefix=channels%2Fstable%2Frelease%2F&delimiter=%2F'
    '&maxResults=100&fields=prefixes%2CnextPageToken';
const _prefix = 'channels/stable/release/';
const _file = 'inventory.json';
const _retrievedAt = '2026-12-01T12:00:00.000Z';

void main() {
  late Directory scratch;
  late Project project;

  setUp(() {
    scratch = Directory.systemTemp.createTempSync('devkit-dart-inventory-');
    project = Project.find(path: scratch.createTempSync('project-').path);
  });

  tearDown(() => scratch.deleteSync(recursive: true));

  void write(String content) =>
      File(project.resolve(_file)).writeAsStringSync(content);

  test(
    'captures fixed official pages and replays semantically sorted releases',
    () async {
      const token = 'value&prefix=channels/dev/#fragment+part';
      final first = _page(['29803', '3.13.10', '3.13.7'], nextToken: token);
      final last = _page(['3.14.0', '3.13.9', 'latest']);
      final transport = _InventoryTransport([first, last]);

      final capture = await transport.capture();

      expect(DartReleaseInventory.officialUrl, _officialUrl);
      expect(transport.requests, [
        Uri.parse(_officialUrl),
        Uri.parse(_officialUrl).replace(
          queryParameters: {
            ...Uri.parse(_officialUrl).queryParameters,
            'pageToken': token,
          },
        ),
      ]);
      expect(transport.closedClients, 2);
      write(capture.content);
      final inventory = await HttpOverrides.runZoned(
        () async => DartReleaseInventory.load(project, _file),
        createHttpClient: (_) => fail('Inventory replay must work offline'),
      );

      expect(inventory.versions.map((version) => version.toString()), [
        '3.13.7',
        '3.13.9',
        '3.13.10',
        '3.14.0',
      ]);
      expect(inventory.source, {
        'path': _file,
        'official_url': _officialUrl,
        'retrieved_at': capture.report['retrieved_at'],
        'authenticity': 'recorded_local_cache',
        'page_sha256': [
          sha256.convert(first).toString(),
          sha256.convert(last).toString(),
        ],
      });
      expect(capture.report['stable_version_count'], 4);
    },
  );

  test('fails capture on a repeated continuation token', () async {
    final transport = _InventoryTransport([
      _page(['3.13.7'], nextToken: 'cursor'),
      _page(['3.13.9'], nextToken: 'cursor'),
    ]);

    await expectLater(transport.capture(), throwsFormatException);
    expect(transport.requests, hasLength(2));
    expect(transport.closedClients, 2);
  });

  test('fails capture when the last allowed page still has a token', () async {
    final transport = _InventoryTransport([
      for (var index = 0; index < 8; index++)
        _page(['3.13.$index'], nextToken: 'cursor-$index'),
    ]);

    await expectLater(transport.capture(), throwsFormatException);
    expect(transport.requests, hasLength(8));
    expect(transport.closedClients, 8);
  });

  test('rejects repeated, unfinished, and extra replay pages', () {
    for (final (pages, description) in [
      (
        [
          _page(['3.13.7'], nextToken: 'next'),
          _page(['3.13.9'], nextToken: 'next'),
        ],
        'repeated token',
      ),
      (
        [
          _page(['3.13.7'], nextToken: 'next'),
        ],
        'unfinished inventory',
      ),
      (
        [
          _page(['3.13.7']),
          _page(['3.13.9']),
        ],
        'extra page',
      ),
    ]) {
      write(_envelope(pages));
      expect(
        () => DartReleaseInventory.load(project, _file),
        throwsFormatException,
        reason: description,
      );
    }
  });

  test('rejects malformed prefixes and duplicate stable versions', () {
    for (final badPrefix in <Object?>[
      3,
      'channels/beta/release/3.13.7/',
      '${_prefix}3.13.7',
      '${_prefix}3.13.7/nested/',
      '${_prefix}3.13.7-beta.1/',
      '${_prefix}03.13.7/',
      '${_prefix}3.13.7/',
    ]) {
      final page = utf8.encode(
        jsonEncode({
          'prefixes': ['${_prefix}3.13.7/', badPrefix],
        }),
      );
      write(_envelope([page]));
      expect(
        () => DartReleaseInventory.load(project, _file),
        throwsFormatException,
        reason: '$badPrefix',
      );
    }
  });

  test('rejects a page whose digest no longer matches', () {
    final first = _page(['3.13.7']);
    final other = _page(['3.13.8']);
    final envelope = jsonDecode(_envelope([first])) as Map<String, dynamic>;
    final page = (envelope['pages'] as List).single as Map<String, dynamic>;
    page['base64'] = base64.encode(other);

    write(jsonEncode(envelope));

    expect(
      () => DartReleaseInventory.load(project, _file),
      throwsFormatException,
    );
  });

  test('rejects an unrecognized source URL and paths outside the project', () {
    final page = _page(['3.13.7']);
    final outside = File('${scratch.path}${Platform.pathSeparator}$_file')
      ..writeAsStringSync(_envelope([page]));
    write(_envelope([page], source: 'https://example.test/$_file'));

    for (final path in [_file, '../$_file', outside.path]) {
      expect(
        () => DartReleaseInventory.load(project, path),
        throwsFormatException,
        reason: path,
      );
    }
  });
}

List<int> _page(List<String> versions, {String? nextToken}) => utf8.encode(
  jsonEncode({
    'prefixes': [for (final version in versions) '$_prefix$version/'],
    if (nextToken != null) 'nextPageToken': nextToken,
  }),
);

String _envelope(List<List<int>> pages, {String source = _officialUrl}) =>
    jsonEncode({
      'schema_version': 1,
      'kind': 'dart_stable_release_inventory',
      'source_url': source,
      'retrieved_at': _retrievedAt,
      'pages': [
        for (final page in pages)
          {
            'sha256': sha256.convert(page).toString(),
            'base64': base64.encode(page),
          },
      ],
    });

final class _InventoryTransport {
  _InventoryTransport(this.pages);

  final List<List<int>> pages;
  final requests = <Uri>[];
  int closedClients = 0;

  Future<({String content, Map<String, Object?> report})> capture() =>
      HttpOverrides.runZoned(
        DartReleaseInventory.capture,
        createHttpClient: (_) => _InventoryClient(this),
      );
}

final class _InventoryClient implements HttpClient {
  _InventoryClient(this.transport);

  final _InventoryTransport transport;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final index = transport.requests.length;
    transport.requests.add(url);
    if (index >= transport.pages.length) fail('Unexpected inventory request');
    return _InventoryRequest(transport.pages[index]);
  }

  @override
  void close({bool force = false}) {
    expect(force, isTrue);
    transport.closedClients++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _InventoryRequest implements HttpClientRequest {
  _InventoryRequest(this.bytes);

  final List<int> bytes;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    return _InventoryResponse(bytes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _InventoryResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _InventoryResponse(this.bytes);

  final List<int> bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => bytes.length;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
