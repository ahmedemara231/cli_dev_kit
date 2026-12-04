import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'pub_package_reviewed_guidance.dart';
import 'sdk_changelog_sections.dart';

const _maxTarBytes = 32 * 1024 * 1024;
const _maxEntries = 4096;
const _maxChangelogBytes = 512 * 1024;
const _blockBytes = 512;
const _gzipInputChunkBytes = 64 * 1024;
const _invalid = FormatException('Invalid package archive.');
const _tooLarge = _ArchiveLimit();
const _changelogPath = 'CHANGELOG.md';
const _probe = [34, 89, 131, 175, 219, 22, 66, 110];
final _probeMember = gzip.encode(_probe);
final _crcTable = List.generate(256, (byte) {
  for (var bit = 0; bit < 8; bit++) {
    byte = (byte >>> 1) ^ (byte.isOdd ? 0xedb88320 : 0);
  }
  return byte;
});

/// Inspects already digest-verified package bytes entirely in memory.
Map<String, Object?> inspectPubPackageChangelog(
  List<int> compressed, {
  required String version,
  ({String package, String digest})? verifiedArchive,
}) {
  try {
    return _inspectTar(_inflateGzip(compressed), version, verifiedArchive);
  } on _ArchiveLimit {
    return {'status': 'too_large'};
  } on FormatException {
    return {'status': 'invalid_archive'};
  }
}

Uint8List _inflateGzip(List<int> compressed) {
  if (compressed.length < 20 ||
      compressed[0] != 0x1f ||
      compressed[1] != 0x8b ||
      compressed[2] != 8 ||
      compressed[3] & 0xe0 != 0) {
    throw _invalid;
  }
  final bytes = compressed is Uint8List
      ? compressed
      : Uint8List.fromList(compressed);
  // Historical pub archives may pad the gzip member to a block boundary.
  // Recover trailing zero bytes that belong to the actual member's trailer.
  final nonzeroEnd = _withoutTrailingZeroes(bytes);
  final output = _GzipOutput();
  final decoder = gzip.decoder.startChunkedConversion(output);
  var offset = 0;
  while (nonzeroEnd - offset > _gzipInputChunkBytes) {
    final next = offset + _gzipInputChunkBytes;
    decoder.addSlice(bytes, offset, next, false);
    offset = next;
  }
  decoder.addSlice(bytes, offset, nonzeroEnd, false);
  final expected = ByteData(8)
    ..setUint32(0, output.checksum, Endian.little)
    ..setUint32(4, output.bytes.length, Endian.little);
  final memberEnd =
      nonzeroEnd + 8 - _withoutTrailingZeroes(expected.buffer.asUint8List());
  if (memberEnd < 20 || memberEnd > bytes.length) throw _invalid;
  final trailer = ByteData.sublistView(bytes, memberEnd - 8, memberEnd);
  if (output.bytes.length != trailer.getUint32(4, Endian.little) ||
      output.checksum != trailer.getUint32(0, Endian.little)) {
    throw _invalid;
  }
  if (memberEnd != nonzeroEnd) {
    decoder.addSlice(bytes, nonzeroEnd, memberEnd, false);
  }
  // The VM decoder can end silently on partial gzip input. It can decode
  // another member only when the current member's framing has completed.
  output.checkingEnd = true;
  decoder.add(_probeMember);
  decoder.close();
  if (output.probeBytes != _probe.length) throw _invalid;
  return output.bytes.takeBytes();
}

final class _GzipOutput extends ByteConversionSink {
  final bytes = BytesBuilder(copy: false);
  int _crc = 0xffffffff;
  bool checkingEnd = false;
  int probeBytes = 0;

  int get checksum => _crc ^ 0xffffffff;

  @override
  void add(List<int> chunk) {
    if (checkingEnd) {
      for (final byte in chunk) {
        if (probeBytes >= _probe.length || byte != _probe[probeBytes++]) {
          throw _invalid;
        }
      }
      return;
    }
    if (chunk.length > _maxTarBytes - bytes.length) throw _tooLarge;
    for (final byte in chunk) {
      _crc = (_crc >>> 8) ^ _crcTable[(_crc ^ byte) & 0xff];
    }
    bytes.add(chunk);
  }

  @override
  void close() {}
}

Map<String, Object?> _inspectTar(
  Uint8List tar,
  String version,
  ({String package, String digest})? verifiedArchive,
) {
  if (tar.length < 2 * _blockBytes || tar.length % _blockBytes != 0) {
    throw _invalid;
  }
  Uint8List? changelog;
  var candidates = 0;
  var status = 'missing';
  var entries = 0;
  for (var offset = 0; offset < tar.length;) {
    final header = Uint8List.sublistView(tar, offset, offset + _blockBytes);
    if (_allZero(header, 0, _blockBytes)) {
      if (tar.length - offset < 2 * _blockBytes ||
          !_allZero(tar, offset, tar.length)) {
        throw _invalid;
      }
      if (candidates > 1) return {'status': 'ambiguous'};
      if (changelog == null) return {'status': status};
      return _changelogReport(changelog, version, verifiedArchive);
    }
    if (++entries > _maxEntries) throw _tooLarge;
    _validateHeaderChecksum(header);
    final flags = header[156];
    if (flags != 0 && (flags < 0x30 || flags > 0x37)) {
      // Extended headers can change the path, type, or size of other entries.
      return {'status': 'unsupported_archive'};
    }

    final magic = latin1.decode(header.sublist(257, 263));
    if (magic != 'ustar\u0000' &&
        magic != 'ustar ' &&
        !_allZero(header, 257, 263)) {
      return {'status': 'unsupported_archive'};
    }
    final name = _headerString(header, 0, 100);
    if (name.isEmpty) throw _invalid;
    final prefix = magic == 'ustar\u0000'
        ? _headerString(header, 345, 155)
        : '';
    var path = prefix.isEmpty ? name : '$prefix/$name';
    if (path.startsWith('./')) path = path.substring(2);
    final directory = flags == 0x35 || (flags == 0 && path.endsWith('/'));
    if (directory && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    final regular = !directory && (flags == 0 || flags == 0x30);
    final size = _entrySize(header);
    if (!regular && flags != 0x37 && size != 0) throw _invalid;
    final start = offset + _blockBytes;
    final paddedSize = (size + _blockBytes - 1) ~/ _blockBytes * _blockBytes;
    if (paddedSize > tar.length - start ||
        !_allZero(tar, start + size, start + paddedSize)) {
      throw _invalid;
    }
    if (path.toLowerCase() == 'changelog.md') {
      candidates++;
      if (!regular) {
        status = 'not_regular';
      } else if (size > _maxChangelogBytes) {
        status = 'too_large';
      } else {
        changelog = Uint8List.sublistView(tar, start, start + size);
      }
    }
    offset = start + paddedSize;
  }
  throw _invalid;
}

Map<String, Object?> _changelogReport(
  Uint8List bytes,
  String version,
  ({String package, String digest})? verifiedArchive,
) {
  final String markdown;
  try {
    markdown = utf8.decode(bytes);
  } on FormatException {
    return {'status': 'invalid_utf8'};
  }
  final digest = sha256.convert(bytes).toString();
  final review = verifiedArchive == null
      ? null
      : reviewedPubPackageChangelog(
          package: verifiedArchive.package,
          version: version,
          archiveDigest: verifiedArchive.digest,
          changelogDigest: digest,
        );
  final section = pubPackageChangelogSection(
    markdown,
    version,
    includeUnclassifiedCoordinates: review != null,
  );
  if (review?.report(section) case final coverage?) {
    section['reviewed_coverage'] = coverage;
  }
  return {
    'status': 'available',
    'path': _changelogPath,
    'sha256': digest,
    'bytes': bytes.length,
    'exact_section': section,
  };
}

void _validateHeaderChecksum(Uint8List header) {
  final checksum = _octal(header, 148, 156, 0x1fe00);
  var sum = 0;
  for (var i = 0; i < _blockBytes; i++) {
    sum += i >= 148 && i < 156 ? 0x20 : header[i];
  }
  if (checksum != sum) throw _invalid;
}

int _entrySize(Uint8List header) {
  if (header[124] < 0x80) return _octal(header, 124, 136, _maxTarBytes);
  // GNU base-256 format uses 0x80 for nonnegative sizes within our limit.
  if (header[124] != 0x80) throw _invalid;
  var value = 0;
  for (var i = 125; i < 136; i++) {
    value = value * 256 + header[i];
    if (value > _maxTarBytes) throw _invalid;
  }
  return value;
}

int _octal(Uint8List bytes, int start, int end, int maxValue) {
  while (start < end && bytes[start] == 0x20) {
    start++;
  }
  final digitsStart = start;
  var value = 0;
  while (start < end && bytes[start] >= 0x30 && bytes[start] <= 0x37) {
    value = value * 8 + bytes[start++] - 0x30;
    if (value > maxValue) throw _invalid;
  }
  if (start == digitsStart) throw _invalid;
  for (; start < end; start++) {
    if (bytes[start] != 0 && bytes[start] != 0x20) throw _invalid;
  }
  return value;
}

String _headerString(Uint8List header, int start, int length) {
  final end = start + length;
  var terminator = start;
  while (terminator < end && header[terminator] != 0) {
    terminator++;
  }
  if (!_allZero(header, terminator, end)) throw _invalid;
  return latin1.decode(Uint8List.sublistView(header, start, terminator));
}

bool _allZero(Uint8List bytes, int start, int end) {
  for (var i = start; i < end; i++) {
    if (bytes[i] != 0) return false;
  }
  return true;
}

int _withoutTrailingZeroes(Uint8List bytes) {
  var end = bytes.length;
  while (end > 0 && bytes[end - 1] == 0) {
    end--;
  }
  return end;
}

final class _ArchiveLimit implements Exception {
  const _ArchiveLimit();
}
