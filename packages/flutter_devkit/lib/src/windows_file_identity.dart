import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef WindowsFileIdentity = ({int volume, int indexHigh, int indexLow});

/// Captures the native identity of an ordinary directory or single-link file.
///
/// Opens the entry itself and rejects all reparse tags, including junctions.
/// Callers must independently guard ancestors and recheck before mutation.
WindowsFileIdentity readWindowsFileIdentity(
  String path, {
  required bool isDirectory,
}) {
  if (!Platform.isWindows) {
    throw UnsupportedError('Native Windows file identity requires Windows.');
  }
  return using((arena) {
    final handle = _createFile(
      path.toNativeUtf16(allocator: arena),
      _readAttributes,
      _shareReadWriteDelete,
      nullptr,
      _openExisting,
      _backupSemantics | _openReparsePoint,
      nullptr,
    );
    if (handle == Pointer<Void>.fromAddress(-1)) throw _unavailable;
    try {
      final info = arena<_FileInformation>();
      if (_getFileInformation(handle, info) == 0) throw _unavailable;
      final entry = info.ref;
      final directory = (entry.attributes & _directoryAttribute) != 0;
      if ((entry.attributes & _reparsePointAttribute) != 0 ||
          directory != isDirectory ||
          (!directory && entry.linkCount != 1)) {
        throw _unavailable;
      }
      return (
        volume: entry.volume,
        indexHigh: entry.indexHigh,
        indexLow: entry.indexLow,
      );
    } finally {
      _closeHandle(handle);
    }
  });
}

const _unavailable = FileSystemException(
  'Could not verify the native Windows file identity.',
);

const _readAttributes = 0x80;
const _shareReadWriteDelete = 0x7;
const _openExisting = 3;
const _backupSemantics = 0x02000000;
const _openReparsePoint = 0x00200000;
const _directoryAttribute = 0x10;
const _reparsePointAttribute = 0x400;

final _kernel32 = DynamicLibrary.open('kernel32.dll');

final _createFile = _kernel32
    .lookupFunction<
      Pointer<Void> Function(
        Pointer<Utf16>,
        Uint32,
        Uint32,
        Pointer<Void>,
        Uint32,
        Uint32,
        Pointer<Void>,
      ),
      Pointer<Void> Function(
        Pointer<Utf16>,
        int,
        int,
        Pointer<Void>,
        int,
        int,
        Pointer<Void>,
      )
    >('CreateFileW');

final _getFileInformation = _kernel32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<_FileInformation>),
      int Function(Pointer<Void>, Pointer<_FileInformation>)
    >('GetFileInformationByHandle');

final _closeHandle = _kernel32
    .lookupFunction<Int32 Function(Pointer<Void>), int Function(Pointer<Void>)>(
      'CloseHandle',
    );

/// BY_HANDLE_FILE_INFORMATION uses DWORDs, including both halves of FILETIME.
final class _FileInformation extends Struct {
  @Uint32()
  external int attributes;

  @Array(6)
  external Array<Uint32> timestamps;

  @Uint32()
  external int volume;

  @Uint32()
  external int sizeHigh;

  @Uint32()
  external int sizeLow;

  @Uint32()
  external int linkCount;

  @Uint32()
  external int indexHigh;

  @Uint32()
  external int indexLow;
}
