import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

bool get isExclusiveFilePublicationSupported =>
    Platform.isLinux || Platform.isMacOS || Platform.isWindows;

/// Publishes a staged regular file without replacing any destination entry.
///
/// The caller owns scope checks, same-volume staging, and staged-file cleanup.
/// On success the stage and the destination are names for the same file.
void publishExclusiveFile(String stagedPath, String destinationPath) {
  if (!isExclusiveFilePublicationSupported) {
    throw const FileSystemException(
      'Exclusive file publication is unavailable on this platform.',
    );
  }
  const failure = FileSystemException('Could not publish the staged file.');
  if (stagedPath.contains('\u0000') || destinationPath.contains('\u0000')) {
    throw failure;
  }
  final bool published;
  try {
    published = using((arena) {
      if (Platform.isWindows) {
        return _createHardLink(
              destinationPath.toNativeUtf16(allocator: arena),
              stagedPath.toNativeUtf16(allocator: arena),
              nullptr,
            ) !=
            0;
      }
      return _link(
            stagedPath.toNativeUtf8(allocator: arena),
            destinationPath.toNativeUtf8(allocator: arena),
          ) ==
          0;
    });
  } on ArgumentError {
    throw failure;
  }
  if (!published) throw failure;
}

final _link = DynamicLibrary.process()
    .lookupFunction<
      Int32 Function(Pointer<Utf8>, Pointer<Utf8>),
      int Function(Pointer<Utf8>, Pointer<Utf8>)
    >('link');

final _createHardLink = DynamicLibrary.open('kernel32.dll')
    .lookupFunction<
      Int32 Function(Pointer<Utf16>, Pointer<Utf16>, Pointer<Void>),
      int Function(Pointer<Utf16>, Pointer<Utf16>, Pointer<Void>)
    >('CreateHardLinkW');
