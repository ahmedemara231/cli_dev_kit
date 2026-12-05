import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

const _connectionTimeout = Duration(seconds: 10);
const _operationTimeout = Duration(seconds: 30);

/// Reads an official release source selected by the caller.
Future<Uint8List> downloadSdkReleaseEvidence(
  Uri uri, {
  required int maxBytes,
  required String sourceName,
  String? accept,
  bool preserveEncoding = false,
}) async {
  if (!uri.isScheme('https') || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    throw FormatException('The $sourceName requires HTTPS.');
  }
  if (maxBytes <= 0) {
    throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be positive.');
  }

  final client = HttpClient();
  try {
    client.connectionTimeout = _connectionTimeout;
    if (preserveEncoding) client.autoUncompress = false;
    return await _readArchive(
      client,
      uri,
      maxBytes,
      sourceName,
      accept,
      preserveEncoding,
    ).timeout(_operationTimeout);
  } on _DownloadFailure catch (failure) {
    throw FormatException(failure.message);
  } on TimeoutException {
    throw FormatException('The $sourceName request timed out.');
  } on Exception {
    throw FormatException('Could not download the $sourceName.');
  } finally {
    client.close(force: true);
  }
}

Future<Uint8List> _readArchive(
  HttpClient client,
  Uri uri,
  int maxBytes,
  String sourceName,
  String? accept,
  bool preserveEncoding,
) async {
  final request = await client.getUrl(uri);
  request.followRedirects = false;
  if (accept != null) request.headers.set(HttpHeaders.acceptHeader, accept);
  if (preserveEncoding) {
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
  }
  final response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    throw _DownloadFailure('The $sourceName server did not return HTTP 200.');
  }

  final tooLarge = _DownloadFailure('The $sourceName is too large.');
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
