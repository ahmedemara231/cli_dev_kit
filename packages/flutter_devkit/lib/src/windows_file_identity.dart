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

/// Path-free native publication diagnostic suitable for CLI output.
final class WindowsConfigPublishFailure extends FileSystemException {
  const WindowsConfigPublishFailure(super.message);
}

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
    return _readPermissions(handle, arena);
  });
}

/// Verifies the staged permissions before a same-volume, handle-based rename.
///
/// The exclusively opened stage cannot be opened through its pathname while
/// its ACL is being changed. Callers retain a verified independent backup.
void replaceWindowsConfigFile(
  String target,
  String staged, {
  required WindowsFileIdentity activeId,
  required WindowsFileIdentity stagedId,
  required WindowsConfigPermissions permissions,
  required void Function() publishing,
}) {
  using((arena) {
    final targetSecurity = _withExistingEntry(target, false, _readControl, (
      targetHandle,
      targetArena,
    ) {
      if (_readIdentity(targetHandle, targetArena, false) != activeId) {
        throw _unavailable;
      }
      return _readSecurity(targetHandle, targetArena, _ownerGroupAndDacl);
    });
    try {
      if (_permissions(targetSecurity, arena) != permissions) {
        throw _unavailable;
      }
      _withExistingEntry(
        staged,
        false,
        _readControl | _writeOwner | _writeDacl | _delete,
        (handle, stageArena) {
          if (_readIdentity(handle, stageArena, false) != stagedId ||
              stagedId.volume != activeId.volume) {
            throw _unavailable;
          }
          final privateSecurity = _readSecurity(
            handle,
            stageArena,
            _ownerGroupAndDacl,
          );
          var attempted = false;
          var published = false;
          try {
            _applySecurity(
              handle,
              targetSecurity,
              stageArena,
              includeOwnership:
                  _permissions(privateSecurity, stageArena).ownerAndGroup !=
                  permissions.ownerAndGroup,
            );
            var observed = _readPermissions(handle, stageArena);
            if (observed.acl != permissions.acl) {
              // The file security API can recompute inherited ACEs relative
              // to the private staging directory. Try assigning the original
              // descriptor directly on the same exclusive handle.
              if (_setKernelSecurity(handle, _dacl, targetSecurity) != 0) {
                observed = _readPermissions(handle, stageArena);
              }
            }
            if (observed.ownerAndGroup != permissions.ownerAndGroup) {
              throw const WindowsConfigPublishFailure(
                'Could not reproduce the Windows configuration owner and group before replacement.',
              );
            }
            if (observed.acl != permissions.acl) {
              final inheritedAcesMatch =
                  observed.acl.replaceAll('ID;', ';') ==
                  permissions.acl.replaceAll('ID;', ';');
              throw WindowsConfigPublishFailure(
                inheritedAcesMatch
                    ? 'Windows changed ACE inheritance while staging the configuration.'
                    : 'Could not reproduce the Windows configuration ACL entries before replacement.',
              );
            }
            // Close the verification handles before replacing the destination.
            // Windows can refuse replacement with a live handle to the target.
            if (readWindowsFileIdentity(target, isDirectory: false) !=
                    activeId ||
                readWindowsConfigPermissions(target) != permissions) {
              throw _unavailable;
            }
            publishing();
            attempted = true;
            _rename(handle, target, stageArena);
            published = true;
          } finally {
            try {
              if (!published) {
                try {
                  final ownershipChanged =
                      _readPermissions(handle, stageArena).ownerAndGroup !=
                      _permissions(privateSecurity, stageArena).ownerAndGroup;
                  _applySecurity(
                    handle,
                    privateSecurity,
                    stageArena,
                    includeOwnership: ownershipChanged,
                  );
                } on FileSystemException {
                  // Discard only our exclusively held stage when no rename
                  // could have occurred and private permissions cannot return.
                  if (!attempted) {
                    final disposition = stageArena<Uint8>()..value = 1;
                    _setFileInformation(
                      handle,
                      _dispositionInfoClass,
                      disposition.cast(),
                      sizeOf<Uint8>(),
                    );
                  }
                }
              }
            } finally {
              _localFree(privateSecurity);
            }
          }
        },
        share: 0,
      );
    } finally {
      _localFree(targetSecurity);
    }
  });
}

WindowsConfigPermissions _readPermissions(Pointer<Void> handle, Arena arena) {
  final descriptor = _readSecurity(handle, arena, _ownerGroupAndDacl);
  try {
    return _permissions(descriptor, arena);
  } finally {
    _localFree(descriptor);
  }
}

WindowsConfigPermissions _permissions(Pointer<Void> descriptor, Arena arena) =>
    (
      ownerAndGroup: _descriptorString(descriptor, arena, _ownerAndGroup),
      acl: _accessDacl(_descriptorString(descriptor, arena, _dacl)),
    );

String _accessDacl(String sddl) {
  final ace = sddl.indexOf('(');
  if (ace == -1) return sddl;
  // AR and AI are auto-inheritance bookkeeping on the descriptor. Preserve
  // protection and the order, inheritance flags and content of every ACE.
  final prefix = sddl.substring(0, ace).replaceAll(RegExp('AR|AI'), '');
  return prefix + sddl.substring(ace);
}

void _applySecurity(
  Pointer<Void> handle,
  Pointer<Void> descriptor,
  Arena arena, {
  required bool includeOwnership,
}) {
  final owner = arena<Pointer<Void>>();
  final group = arena<Pointer<Void>>();
  final dacl = arena<Pointer<Void>>();
  final present = arena<Int32>();
  final defaulted = arena<Int32>();
  final control = arena<Uint16>();
  final revision = arena<Uint32>();
  if (_getDescriptorDacl(descriptor, present, dacl, defaulted) == 0 ||
      present.value == 0 ||
      dacl.value == nullptr ||
      _getDescriptorControl(descriptor, control, revision) == 0) {
    throw _unavailable;
  }
  if (includeOwnership &&
      (_getDescriptorOwner(descriptor, owner, defaulted) == 0 ||
          _getDescriptorGroup(descriptor, group, defaulted) == 0 ||
          owner.value == nullptr ||
          group.value == nullptr)) {
    throw _unavailable;
  }
  final protection = (control.value & _daclProtected) != 0
      ? _protectDacl
      : _unprotectDacl;
  if (_setSecurityInfo(
        handle,
        _fileObject,
        _dacl | protection | (includeOwnership ? _ownerAndGroup : 0),
        owner.value,
        group.value,
        dacl.value,
        nullptr,
      ) !=
      0) {
    throw _unavailable;
  }
}

void _rename(Pointer<Void> handle, String target, Arena arena) {
  final targetUnits = target.codeUnits;
  final nameBytes = targetUnits.length * sizeOf<Uint16>();
  final bufferSize =
      sizeOf<_RenameInformation>() + nameBytes + sizeOf<Uint16>();
  final buffer = arena<Uint8>(bufferSize);
  final header = buffer.cast<_RenameInformation>().ref;
  header.replace = 1;
  header.nameLength = nameBytes;
  // FILE_RENAME_INFO stores its flexible UTF-16 name directly after the length.
  final nameOffset = 2 * sizeOf<IntPtr>() + sizeOf<Uint32>();
  (buffer + nameOffset)
      .cast<Uint16>()
      .asTypedList(targetUnits.length)
      .setAll(0, targetUnits);
  final getLastError = _getLastError;
  if (_setFileInformation(
        handle,
        _renameInfoClass,
        buffer.cast(),
        bufferSize,
      ) ==
      0) {
    final code = getLastError();
    throw WindowsConfigPublishFailure(
      'Windows could not rename the verified configuration over the active file (error $code).',
    );
  }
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

  WindowsFileIdentity verify(String path, {required bool isDirectory}) {
    return _withExistingEntry(
      path,
      isDirectory,
      _readAttributes | _readControl,
      (handle, arena) {
        final identity = _readIdentity(handle, arena, isDirectory);
        const flags = _ownerAndDacl;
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
  T Function(Pointer<Void>, Arena) action, {
  int share = _shareReadWriteDelete,
}) {
  if (!Platform.isWindows) {
    throw UnsupportedError('Native Windows file metadata requires Windows.');
  }
  return using((arena) {
    final handle = _createFile(
      path.toNativeUtf16(allocator: arena),
      access,
      share,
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
const _writeDacl = 0x00040000;
const _delete = 0x00010000;
const _daclProtected = 0x1000;
const _protectDacl = 0x80000000;
const _unprotectDacl = 0x20000000;
const _renameInfoClass = 3;
const _dispositionInfoClass = 4;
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

final _getLastError = _kernel32
    .lookupFunction<Uint32 Function(), int Function()>('GetLastError');

final _setFileInformation = _kernel32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, Pointer<Void>, Uint32),
      int Function(Pointer<Void>, int, Pointer<Void>, int)
    >('SetFileInformationByHandle');

final _getDescriptorDacl = _advapi32
    .lookupFunction<
      Int32 Function(
        Pointer<Void>,
        Pointer<Int32>,
        Pointer<Pointer<Void>>,
        Pointer<Int32>,
      ),
      int Function(
        Pointer<Void>,
        Pointer<Int32>,
        Pointer<Pointer<Void>>,
        Pointer<Int32>,
      )
    >('GetSecurityDescriptorDacl');

final _getDescriptorControl = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Uint16>, Pointer<Uint32>),
      int Function(Pointer<Void>, Pointer<Uint16>, Pointer<Uint32>)
    >('GetSecurityDescriptorControl');

typedef _DescriptorSidNative = Int32 Function(
  Pointer<Void>,
  Pointer<Pointer<Void>>,
  Pointer<Int32>,
);
typedef _DescriptorSidDart = int Function(
  Pointer<Void>,
  Pointer<Pointer<Void>>,
  Pointer<Int32>,
);

final _getDescriptorOwner = _advapi32
    .lookupFunction<_DescriptorSidNative, _DescriptorSidDart>(
      'GetSecurityDescriptorOwner',
    );
final _getDescriptorGroup = _advapi32
    .lookupFunction<_DescriptorSidNative, _DescriptorSidDart>(
      'GetSecurityDescriptorGroup',
    );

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

final _setKernelSecurity = _advapi32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Uint32, Pointer<Void>),
      int Function(Pointer<Void>, int, Pointer<Void>)
    >('SetKernelObjectSecurity');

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

final class _RenameInformation extends Struct {
  @Uint32()
  external int replace;

  external Pointer<Void> rootDirectory;

  @Uint32()
  external int nameLength;
}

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
