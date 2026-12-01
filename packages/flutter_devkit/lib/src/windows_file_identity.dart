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
  return _withExistingEntry(path, isDirectory, _readAttributes, (
    handle,
    arena,
  ) {
    return _readIdentity(handle, arena, isDirectory);
  });
}

typedef WindowsConfigPermissions = ({String ownerAndGroup, String acl});

/// Requires an NTFS file and captures the owner, group and discretionary ACL.
WindowsConfigPermissions readWindowsConfigPermissions(String path) {
  return _withExistingEntry(path, false, _readAttributes | _readControl, (
    handle,
    arena,
  ) {
    _readIdentity(handle, arena, false);
    final fileSystem = arena<Uint16>(32).cast<Utf16>();
    if (_volumeInformation(
              handle,
              nullptr,
              0,
              nullptr,
              nullptr,
              nullptr,
              fileSystem,
              32,
            ) ==
            0 ||
        fileSystem.toDartString() != 'NTFS') {
      throw _unavailable;
    }
    final descriptor = _readSecurity(handle, arena, _ownerGroupAndDacl);
    try {
      return (
        ownerAndGroup: _descriptorString(descriptor, arena, _ownerAndGroup),
        acl: _descriptorString(descriptor, arena, _dacl),
      );
    } finally {
      _localFree(descriptor);
    }
  });
}

/// Copies owner and primary group to the staged file while keeping its DACL.
void matchWindowsConfigOwnership(String target, String staged) {
  _withExistingEntry(target, false, _readControl, (sourceHandle, arena) {
    _readIdentity(sourceHandle, arena, false);
    final owner = arena<Pointer<Void>>();
    final group = arena<Pointer<Void>>();
    final descriptor = arena<Pointer<Void>>();
    if (_getSecurityInfo(
          sourceHandle,
          _fileObject,
          _ownerAndGroup,
          owner,
          group,
          nullptr,
          nullptr,
          descriptor,
        ) !=
        0) {
      throw _unavailable;
    }
    try {
      if (owner.value == nullptr || group.value == nullptr) throw _unavailable;
      _withExistingEntry(staged, false, _writeOwner, (
        stagedHandle,
        stageArena,
      ) {
        _readIdentity(stagedHandle, stageArena, false);
        if (_setSecurityInfo(
              stagedHandle,
              _fileObject,
              _ownerAndGroup,
              owner.value,
              group.value,
              nullptr,
              nullptr,
            ) !=
            0) {
          throw _unavailable;
        }
      });
    } finally {
      _localFree(descriptor.value);
    }
  });
}

/// Publishes using the native replacement which merges target permissions.
/// Callers must retain an independent verified backup before calling.
void replaceWindowsConfigFile(String target, String staged) {
  if (!Platform.isWindows) {
    throw UnsupportedError('Native Windows replacement requires Windows.');
  }
  using((arena) {
    if (_replaceFile(
          target.toNativeUtf16(allocator: arena),
          staged.toNativeUtf16(allocator: arena),
          nullptr,
          0, // Strict ACL and metadata merge.
          nullptr,
          nullptr,
        ) ==
        0) {
      throw _unavailable;
    }
  });
}

/// Creates and verifies recovery entries with an owner-only, protected DACL.
///
/// Create directories and files individually so file privacy is independent of
/// directory traversal checks. Callers must guard all ancestor paths.
final class WindowsPrivateConfigStorage {
  WindowsPrivateConfigStorage() : _sid = _currentUserSid();

  final String _sid;

  void createDirectory(String path) {
    _withPrivateAttributes((attributes, arena) {
      final nativePath = path.toNativeUtf16(allocator: arena);
      if (_createDirectory(nativePath, attributes) == 0) throw _unavailable;
    });
    verify(path, isDirectory: true);
  }

  void createFile(String path) {
    _withPrivateAttributes((attributes, arena) {
      final handle = _createFile(
        path.toNativeUtf16(allocator: arena),
        _readAttributes,
        _shareReadWriteDelete,
        attributes.cast(),
        _createNew,
        _normalAttribute,
        nullptr,
      );
      if (handle == _invalidHandle) throw _unavailable;
      _closeHandle(handle);
    });
    verify(path, isDirectory: false);
  }

  WindowsFileIdentity verify(
    String path, {
    required bool isDirectory,
    bool verifyOwner = true,
  }) {
    return _withExistingEntry(
      path,
      isDirectory,
      _readAttributes | _readControl,
      (handle, arena) {
        final identity = _readIdentity(handle, arena, isDirectory);
        final flags = verifyOwner ? _ownerAndDacl : _dacl;
        final security = _readSecurity(handle, arena, flags);
        try {
          final actual = _descriptorString(security, arena, flags);
          _withPrivateAttributes((attributes, innerArena) {
            final expected = _descriptorString(
              attributes.ref.descriptor,
              innerArena,
              flags,
            );
            // The filesystem can mark a protected DACL auto-inherited
            // even though its explicit ACE is unchanged.
            if (expected != actual.replaceFirst('D:PAI(', 'D:P(')) {
              throw _unavailable;
            }
          });
          return identity;
        } finally {
          _localFree(security);
        }
      },
    );
  }

  void _withPrivateAttributes(
    void Function(Pointer<_SecurityAttributes>, Arena) action,
  ) {
    using((arena) {
      final descriptor = arena<Pointer<Void>>();
      final sddl = 'O:${_sid}D:P(A;;FA;;;$_sid)'.toNativeUtf16(
        allocator: arena,
      );
      if (_parseDescriptor(sddl, 1, descriptor, nullptr) == 0) {
        throw _unavailable;
      }
      try {
        final attributes = arena<_SecurityAttributes>()
          ..ref.length = sizeOf<_SecurityAttributes>()
          ..ref.descriptor = descriptor.value;
        action(attributes, arena);
      } finally {
        _localFree(descriptor.value);
      }
    });
  }
}

T _withExistingEntry<T>(
  String path,
  bool isDirectory,
  int access,
  T Function(Pointer<Void>, Arena) action,
) {
  if (!Platform.isWindows) {
    throw UnsupportedError('Native Windows file metadata requires Windows.');
  }
  return using((arena) {
    final handle = _createFile(
      path.toNativeUtf16(allocator: arena),
      access,
      _shareReadWriteDelete,
      nullptr,
      _openExisting,
      _backupSemantics | _openReparsePoint,
      nullptr,
    );
    if (handle == _invalidHandle) throw _unavailable;
    try {
      return action(handle, arena);
    } finally {
      _closeHandle(handle);
    }
  });
}

WindowsFileIdentity _readIdentity(
  Pointer<Void> handle,
  Arena arena,
  bool isDirectory,
) {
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
}

String _currentUserSid() {
  if (!Platform.isWindows) {
    throw UnsupportedError(
      'Native Windows security metadata requires Windows.',
    );
  }
  return using((arena) {
    final token = arena<Pointer<Void>>();
    // GetCurrentProcess returns the pseudo-handle with value -1.
    if (_openProcessToken(_invalidHandle, _tokenQuery, token) == 0) {
      throw _unavailable;
    }
    try {
      final size = arena<Uint32>();
      _getTokenInformation(token.value, _tokenUser, nullptr, 0, size);
      if (size.value == 0 || size.value > 65536) throw _unavailable;
      final data = arena<Uint8>(size.value).cast<Void>();
      if (_getTokenInformation(
            token.value,
            _tokenUser,
            data,
            size.value,
            size,
          ) ==
          0) {
        throw _unavailable;
      }
      // TOKEN_USER begins with SID_AND_ATTRIBUTES, whose first field is PSID.
      final sid = data.cast<Pointer<Void>>().value;
      final text = arena<Pointer<Utf16>>();
      if (_sidToString(sid, text) == 0) throw _unavailable;
      try {
        return text.value.toDartString();
      } finally {
        _localFree(text.value.cast());
      }
    } finally {
      _closeHandle(token.value);
    }
  });
}

Pointer<Void> _readSecurity(Pointer<Void> handle, Arena arena, int flags) {
  final descriptor = arena<Pointer<Void>>();
  if (_getSecurityInfo(
        handle,
        _fileObject,
        flags,
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        descriptor,
      ) !=
      0) {
    throw _unavailable;
  }
  return descriptor.value;
}

String _descriptorString(Pointer<Void> descriptor, Arena arena, int flags) {
  final output = arena<Pointer<Utf16>>();
  if (_formatDescriptor(descriptor, 1, flags, output, nullptr) == 0) {
    throw _unavailable;
  }
  try {
    return output.value.toDartString();
  } finally {
    _localFree(output.value.cast());
  }
}

const _unavailable = FileSystemException(
  'Could not verify the native Windows file identity.',
);

const _readControl = 0x00020000;
const _writeOwner = 0x00080000;
const _tokenQuery = 0x0008;
const _tokenUser = 1;
const _fileObject = 1;
const _dacl = 0x4;
const _ownerAndDacl = 0x5;
const _ownerAndGroup = 0x3;
const _ownerGroupAndDacl = 0x7;
const _createNew = 1;
const _normalAttribute = 0x80;

final _invalidHandle = Pointer<Void>.fromAddress(-1);

const _readAttributes = 0x80;
const _shareReadWriteDelete = 0x7;
const _openExisting = 3;
const _backupSemantics = 0x02000000;
const _openReparsePoint = 0x00200000;
const _directoryAttribute = 0x10;
const _reparsePointAttribute = 0x400;

final _kernel32 = DynamicLibrary.open('kernel32.dll');
final _advapi32 = DynamicLibrary.open('advapi32.dll');

final _volumeInformation = _kernel32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Utf16>,
        Uint32,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Utf16>,
        Uint32,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Utf16>,
        int,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Uint32>,
        Pointer<Utf16>,
        int,
      )
    >('GetVolumeInformationByHandleW');

final _replaceFile = _kernel32
    .lookupFunction<
      Int32 Function(
        Pointer<Utf16>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        Uint32,
        Pointer<Void>,
        Pointer<Void>,
      ),
      int Function(
        Pointer<Utf16>,
        Pointer<Utf16>,
        Pointer<Utf16>,
        int,
        Pointer<Void>,
        Pointer<Void>,
      )
    >('ReplaceFileW');

final _createDirectory = _kernel32
    .lookupFunction<
      Int32 Function(Pointer<Utf16>, Pointer<_SecurityAttributes>),
      int Function(Pointer<Utf16>, Pointer<_SecurityAttributes>)
    >('CreateDirectoryW');

final _localFree = _kernel32
    .lookupFunction<
      Pointer<Void> Function(Pointer<Void>),
      Pointer<Void> Function(Pointer<Void>)
    >('LocalFree');

final _openProcessToken = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, Pointer<Pointer<Void>>),
      int Function(Pointer<Void>, int, Pointer<Pointer<Void>>)
    >('OpenProcessToken');

final _getTokenInformation = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Uint32,
        Pointer<Void>,
        Uint32,
        Pointer<Uint32>,
      ),
      int Function(Pointer<Void>, int, Pointer<Void>, int, Pointer<Uint32>)
    >('GetTokenInformation');

final _sidToString = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Pointer<Utf16>>),
      int Function(Pointer<Void>, Pointer<Pointer<Utf16>>)
    >('ConvertSidToStringSidW');

final _parseDescriptor = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Utf16>,
        Uint32,
        Pointer<Pointer<Void>>,
        Pointer<Uint32>,
      ),
      int Function(Pointer<Utf16>, int, Pointer<Pointer<Void>>, Pointer<Uint32>)
    >('ConvertStringSecurityDescriptorToSecurityDescriptorW');

final _formatDescriptor = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Uint32,
        Uint32,
        Pointer<Pointer<Utf16>>,
        Pointer<Uint32>,
      ),
      int Function(
        Pointer<Void>,
        int,
        int,
        Pointer<Pointer<Utf16>>,
        Pointer<Uint32>,
      )
    >('ConvertSecurityDescriptorToStringSecurityDescriptorW');

final _setSecurityInfo = _advapi32
    .lookupFunction<
      Uint32 Function(
        Pointer<Void>,
        Uint32,
        Uint32,
        Pointer<Void>,
        Pointer<Void>,
        Pointer<Void>,
        Pointer<Void>,
      ),
      int Function(
        Pointer<Void>,
        int,
        int,
        Pointer<Void>,
        Pointer<Void>,
        Pointer<Void>,
        Pointer<Void>,
      )
    >('SetSecurityInfo');

final _getSecurityInfo = _advapi32
    .lookupFunction<
      Uint32 Function(
        Pointer<Void>,
        Uint32,
        Uint32,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
      ),
      int Function(
        Pointer<Void>,
        int,
        int,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
        Pointer<Pointer<Void>>,
      )
    >('GetSecurityInfo');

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

final class _SecurityAttributes extends Struct {
  @Uint32()
  external int length;

  external Pointer<Void> descriptor;

  @Int32()
  external int inheritHandle;
}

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
