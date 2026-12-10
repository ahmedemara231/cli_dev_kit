import 'dart:io';

import 'package:crypto/crypto.dart';

import 'project.dart';

/// Reads and decodes a bounded immutable record within the project.
({Map<String, Object?> record, String sha256}) readSnapshotRecord(
  Project project,
  String relative,
  Map<String, Object?> Function(List<int>) decode,
  FormatException invalid, {
  int maxBytes = maxProjectDocumentBytes,
}) {
  try {
    final path = project.resolve(relative);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw invalid;
    }
    final before = FileStat.statSync(path);
    if (before.type != FileSystemEntityType.file || before.size > maxBytes) {
      throw invalid;
    }
    final input = File(path).openSync();
    final List<int> bytes;
    try {
      bytes = input.readSync(maxBytes + 1);
      if (before.size != bytes.length || input.lengthSync() != bytes.length) {
        throw invalid;
      }
    } finally {
      input.closeSync();
    }
    final after = FileStat.statSync(project.resolve(relative));
    if (after.type != FileSystemEntityType.file ||
        after.size != before.size ||
        after.mode != before.mode ||
        after.modified != before.modified ||
        after.changed != before.changed) {
      throw invalid;
    }
    return (record: decode(bytes), sha256: sha256.convert(bytes).toString());
  } on FormatException {
    throw invalid;
  } on FileSystemException {
    throw invalid;
  }
}
