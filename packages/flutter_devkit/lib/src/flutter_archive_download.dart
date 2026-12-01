import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

const _connectionTimeout = Duration(seconds: 10);
const _operationTimeout = Duration(seconds: 30);

/// Reads the official archive index selected by the caller.
Future<Uint8List> downloadFlutterArchive(
  Uri uri, {
  required int maxBytes,
}) async {
  if (!uri.isScheme('https') || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    throw const FormatException('The Flutter archive index requires HTTPS.');
  }
  if (maxBytes <= 0) {
    throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be positive.');
  }

  final client = HttpClient();
  try {
    client.connectionTimeout = _connectionTimeout;
    return await _readArchive(client, uri, maxBytes).timeout(_operationTimeout);
  } on _DownloadFailure catch (failure) {
    throw FormatException(failure.message);
  } on TimeoutException {
    throw const FormatException('The Flutter archive index request timed out.');
  } on Exception {
    throw const FormatException(
      'Could not download the Flutter archive index.',
    );
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List> _readArchive(HttpClient client, Uri uri, int maxBytes) async {
  final request = await client.getUrl(uri);
  request.followRedirects = false;
  final response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    throw const _DownloadFailure(
      'The Flutter archive index server did not return HTTP 200.',
    );
  }

  const tooLarge = _DownloadFailure('The Flutter archive index is too large.');
  if (response.contentLength > maxBytes) throw tooLarge;

  final bytes = BytesBuilder(copy: false);
  await for (final chunk in response) {
    if (chunk.length > maxBytes - bytes.length) throw tooLarge;
    bytes.add(chunk);
  }
  return bytes.takeBytes();
}

final class _DownloadFailure implements Exception {
  const _DownloadFailure(this.message);

  final String message;
}
