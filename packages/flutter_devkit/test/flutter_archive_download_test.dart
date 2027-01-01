import 'dart:async';
import 'dart:io';

import 'package:flutter_devkit/src/flutter_archive_download.dart';
import 'package:test/test.dart';

final _archive = Uri.parse(
  'https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json',
);

void main() {
  Future<List<int>> download(_TestClient client, {int maxBytes = 4}) =>
      HttpOverrides.runZoned(
        () => downloadSdkReleaseEvidence(
          _archive,
          maxBytes: maxBytes,
          sourceName: 'Flutter archive index',
        ),
        createHttpClient: (_) => client,
      );

  test(
    'refuses insecure URLs and embedded credentials before creating a client',
    () async {
      await HttpOverrides.runZoned(() async {
        for (final uri in [
          Uri.parse('http://storage.googleapis.com/index.json'),
          Uri.parse(
            'https://synthetic-user:synthetic-secret@storage.googleapis.com/index.json',
          ),
        ]) {
          await expectLater(
            downloadSdkReleaseEvidence(
              uri,
              maxBytes: 4,
              sourceName: 'Flutter archive index',
            ),
            throwsA(
              isA<FormatException>().having(
                (error) => error.message,
                'message',
                isNot(contains('synthetic-secret')),
              ),
            ),
          );
        }
      }, createHttpClient: (_) => fail('Unexpected HTTP client'));
    },
  );

  test('streams exact-limit bytes and closes the client', () async {
    final client = _client(HttpStatus.ok, 4, [
      [1, 2],
      [3, 4],
    ]);
    expect(await download(client), [1, 2, 3, 4]);
    expect(client.uri, _archive);
    expect(client.connectionTimeout, const Duration(seconds: 10));
    expect(client.request!.followRedirects, isFalse);
    expect(client.closed, isTrue);
  });

  test('rejects HTTP redirects without reading response bytes', () async {
    final client = _client(HttpStatus.found, 4, [
      [1, 2, 3, 4],
    ]);
    await expectLater(download(client), _failsWith('HTTP 200'));
    expect(client.request!.followRedirects, isFalse);
    expect(client.request!.response.listening, isFalse);
    expect(client.closed, isTrue);
  });

  test('rejects an oversized advertised response before streaming', () async {
    final client = _client(HttpStatus.ok, 5, [
      [1, 2],
      [3, 4, 5],
    ]);
    await expectLater(download(client), _failsWith('too large'));
    expect(client.request!.response.listening, isFalse);
    expect(client.closed, isTrue);
  });

  test('bounds bytes when a response has no advertised length', () async {
    final client = _client(HttpStatus.ok, -1, [
      [1, 2],
      [3, 4, 5],
    ]);
    await expectLater(download(client), _failsWith('too large'));
    expect(client.request!.response.listening, isTrue);
    expect(client.closed, isTrue);
  });

  test(
    'hides transport diagnostics and closes after connection failure',
    () async {
      final client = _TestClient();
      await expectLater(download(client), _failsWith('Could not download'));
      expect(client.closed, isTrue);
    },
  );

  test('closes a stalled client at the absolute deadline', () async {
    final body = StreamController<List<int>>();
    final response = _TestResponse(HttpStatus.ok, -1, body.stream);
    final client = _TestClient(_TestRequest(response));
    final operation = runZoned(
      () => download(client),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) =>
            parent.createTimer(
              zone,
              duration == const Duration(seconds: 30)
                  ? Duration.zero
                  : duration,
              callback,
            ),
      ),
    );
    try {
      await expectLater(operation, _failsWith('timed out'));
      expect(response.listening, isTrue);
      expect(client.closed, isTrue);
    } finally {
      await body.close();
    }
  });
}

_TestClient _client(int status, int length, List<List<int>> chunks) =>
    _TestClient(
      _TestRequest(_TestResponse(status, length, Stream.fromIterable(chunks))),
    );

Matcher _failsWith(String message) => throwsA(
  isA<FormatException>().having(
    (error) => error.message,
    'message',
    allOf(contains(message), isNot(contains('synthetic-secret'))),
  ),
);

final class _TestClient implements HttpClient {
  _TestClient([this.request]);

  final _TestRequest? request;
  Uri? uri;
  bool closed = false;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    uri = url;
    return request ?? (throw const HttpException('synthetic-secret'));
  }

  @override
  void close({bool force = false}) {
    expect(force, isTrue);
    closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _TestRequest implements HttpClientRequest {
  _TestRequest(this.response);

  final _TestResponse response;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _TestResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _TestResponse(this.statusCode, this.contentLength, this.body);

  @override
  final int statusCode;

  @override
  final int contentLength;

  final Stream<List<int>> body;
  bool listening = false;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    listening = true;
    return body.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
