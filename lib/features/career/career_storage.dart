import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:simulation_core/simulation_core.dart';

import 'rollover_isolate_workers.dart';

class GmCareerStorageException implements Exception {
  const GmCareerStorageException(this.message, [this.cause]);
  final String message;
  final Object? cause;

  @override
  String toString() => cause != null
      ? 'GmCareerStorageException: $message (Caused by: $cause)'
      : 'GmCareerStorageException: $message';
}

/// Abstract storage interface for persistent GM Career data.
///
/// Designed to support multiple save slots via the optional [slot] parameter
/// while maintaining a single authoritative career slot by default.
abstract interface class GmCareerStorage {
  Future<String?> read({String slot = 'default'});
  Future<void> write(String data, {String slot = 'default'});
  Future<void> clear({String slot = 'default'});
  Future<bool> hasSave({String slot = 'default'});
}

/// Abstract archive storage interface for immutable per-season archives.
abstract interface class GmCareerArchiveStorage {
  Future<void> writeArchive({
    required int seasonYear,
    required String archiveJson,
    required String expectedDigest,
    String slot = 'default',
    String? careerId,
  });

  Future<String?> readArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  });

  Future<bool> hasArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  });

  Future<void> clearArchives({String slot = 'default', String? careerId});
}

/// In-memory storage implementation for tests and web preview demonstrations.
class InMemoryGmCareerStorage
    implements GmCareerStorage, GmCareerArchiveStorage {
  InMemoryGmCareerStorage([Map<String, String?>? initialSlots])
    : _slots = initialSlots ?? {};

  final Map<String, String?> _slots;
  final Map<(String, String, int), String> _archives = {};
  final Map<(String, String), String> _replacedBackups = {};
  bool shouldThrowOnRead = false;
  bool shouldThrowOnWrite = false;
  bool shouldThrowOnClear = false;
  bool shouldThrowOnWriteArchive = false;
  bool shouldThrowOnReadArchive = false;
  bool shouldThrowOnWriteBackup = false;

  void _validateCareerId(String? careerId) {
    if (careerId != null && careerId.trim().isEmpty) {
      throw const GmCareerStorageException('Invalid empty careerId');
    }
  }

  @override
  Future<String?> read({String slot = 'default'}) async {
    if (shouldThrowOnRead) {
      throw const GmCareerStorageException('Injected in-memory read error');
    }
    return _slots[slot];
  }

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    if (shouldThrowOnWrite) {
      throw const GmCareerStorageException('Injected in-memory write error');
    }
    _slots[slot] = data;
  }

  /// Safely replaces an existing active career in [slot] while retaining a
  /// verified recoverable snapshot of the previous career.
  Future<void> replaceActiveCareer(
    String newCareerJson, {
    String slot = 'default',
  }) async {
    try {
      GmCareerCodec.decode(newCareerJson);
    } catch (e) {
      throw GmCareerStorageException(
        'Cannot replace career with invalid payload: $e',
        e,
      );
    }

    final existingRaw = await read(slot: slot);
    if (existingRaw != null && existingRaw.trim().isNotEmpty) {
      final GmCareer oldCareer;
      try {
        oldCareer = GmCareerCodec.decode(existingRaw);
      } catch (e) {
        throw GmCareerStorageException(
          'Cannot safely replace unreadable active career in slot "$slot": $e',
          e,
        );
      }
      if (shouldThrowOnWriteBackup) {
        throw const GmCareerStorageException(
          'Injected in-memory backup write error',
        );
      }
      _replacedBackups[(slot, oldCareer.id)] = existingRaw;
      final verified = _replacedBackups[(slot, oldCareer.id)];
      if (verified == null ||
          GmCareerCodec.decode(verified).id != oldCareer.id) {
        throw const GmCareerStorageException(
          'Replaced career backup verification failed',
        );
      }
    }

    await write(newCareerJson, slot: slot);
  }

  Future<String?> readReplacedCareerBackup({
    required String careerId,
    String slot = 'default',
  }) async {
    _validateCareerId(careerId);
    final raw = _replacedBackups[(slot, careerId)];
    if (raw == null) return null;
    final decoded = GmCareerCodec.decode(raw);
    if (decoded.id != careerId) {
      throw GmCareerStorageException(
        'Replaced career backup identity mismatch for "$careerId"',
      );
    }
    return raw;
  }

  Future<List<String>> listReplacedCareerIds({String slot = 'default'}) async {
    final ids = [
      for (final key in _replacedBackups.keys)
        if (key.$1 == slot) key.$2,
    ]..sort();
    return ids;
  }

  Future<void> restoreReplacedCareer({
    required String careerId,
    String slot = 'default',
  }) async {
    final backupJson = await readReplacedCareerBackup(
      careerId: careerId,
      slot: slot,
    );
    if (backupJson == null) {
      throw GmCareerStorageException(
        'No recoverable backup found for career "$careerId" in slot "$slot"',
      );
    }
    final currentRaw = await read(slot: slot);
    if (currentRaw != null && currentRaw.trim().isNotEmpty) {
      try {
        final current = GmCareerCodec.decode(currentRaw);
        if (current.id != careerId) {
          await replaceActiveCareer(backupJson, slot: slot);
          return;
        }
      } catch (_) {}
    }
    await write(backupJson, slot: slot);
  }

  @override
  Future<void> clear({String slot = 'default'}) async {
    if (shouldThrowOnClear) {
      throw const GmCareerStorageException('Injected in-memory clear error');
    }
    _slots.remove(slot);
    await clearArchives(slot: slot);
  }

  @override
  Future<bool> hasSave({String slot = 'default'}) async {
    final data = _slots[slot];
    return data != null && data.trim().isNotEmpty;
  }

  @override
  Future<void> writeArchive({
    required int seasonYear,
    required String archiveJson,
    required String expectedDigest,
    String slot = 'default',
    String? careerId,
  }) async {
    _validateCareerId(careerId);
    if (shouldThrowOnWriteArchive) {
      throw const GmCareerStorageException(
        'Injected in-memory archive write error',
      );
    }
    if (SeasonArchiveCodec.digestOf(archiveJson) != expectedDigest) {
      throw const GmCareerStorageException(
        'Archive payload digest does not match expectedDigest',
      );
    }
    if (careerId != null) {
      try {
        SeasonArchiveCodec.decodeAndVerify(
          archiveJson,
          expectedDigest: expectedDigest,
          expectedCareerId: careerId,
          expectedSeasonYear: seasonYear,
        );
      } catch (e) {
        throw GmCareerStorageException(
          'Invalid incoming season archive for slot "$slot" career "$careerId" year $seasonYear: $e',
          e,
        );
      }
    }

    final key = (slot, careerId ?? '', seasonYear);
    final existing = _archives[key];
    if (existing != null) {
      if (SeasonArchiveCodec.digestOf(existing) == expectedDigest) {
        return;
      }
      throw GmCareerStorageException(
        'Conflicting historical archive already exists for slot "$slot" year $seasonYear',
      );
    }

    if (careerId != null) {
      final legacy = _archives[(slot, '', seasonYear)];
      if (legacy != null) {
        try {
          final legacyDigest = SeasonArchiveCodec.digestOf(legacy);
          final legacyArchive = SeasonArchiveCodec.decodeAndVerify(
            legacy,
            expectedDigest: legacyDigest,
            expectedSeasonYear: seasonYear,
          );
          if (legacyArchive.careerId == careerId) {
            if (legacyDigest == expectedDigest) {
              // Verified non-destructive promotion into career-scoped key.
              _archives[key] = legacy;
              return;
            }
            throw GmCareerStorageException(
              'Conflicting historical archive already exists for slot "$slot" '
              'year $seasonYear (career "${legacyArchive.careerId}")',
            );
          }
        } catch (e) {
          if (e is GmCareerStorageException) rethrow;
        }
      }
    }

    _archives[key] = archiveJson;
  }

  String? _activeCareerIdSync(String slot) {
    final raw = _slots[slot];
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return GmCareerCodec.decode(raw).id;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> readArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  }) async {
    _validateCareerId(careerId);
    if (shouldThrowOnReadArchive) {
      throw const GmCareerStorageException(
        'Injected in-memory archive read error',
      );
    }
    final effectiveCareerId = careerId ?? _activeCareerIdSync(slot);
    if (effectiveCareerId != null) {
      final scoped = _archives[(slot, effectiveCareerId, seasonYear)];
      if (scoped != null) {
        return scoped;
      }
    }
    final legacy = _archives[(slot, '', seasonYear)];
    if (legacy != null) {
      if (effectiveCareerId != null) {
        final SeasonArchive legacyArchive;
        try {
          legacyArchive = SeasonArchiveCodec.decodeAndVerify(
            legacy,
            expectedDigest: SeasonArchiveCodec.digestOf(legacy),
            expectedSeasonYear: seasonYear,
          );
        } catch (e) {
          throw GmCareerStorageException(
            'Corrupt legacy historical archive for slot "$slot" year $seasonYear: $e',
            e,
          );
        }
        if (legacyArchive.careerId == effectiveCareerId) {
          return legacy;
        }
        return null;
      }
      return legacy;
    }
    return null;
  }

  @override
  Future<bool> hasArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  }) async {
    _validateCareerId(careerId);
    final effectiveCareerId = careerId ?? _activeCareerIdSync(slot);
    if (effectiveCareerId != null) {
      final scoped = _archives[(slot, effectiveCareerId, seasonYear)];
      if (scoped != null && scoped.trim().isNotEmpty) {
        return true;
      }
    }
    final legacy = _archives[(slot, '', seasonYear)];
    if (legacy != null && legacy.trim().isNotEmpty) {
      if (effectiveCareerId != null) {
        final SeasonArchive legacyArchive;
        try {
          legacyArchive = SeasonArchiveCodec.decodeAndVerify(
            legacy,
            expectedDigest: SeasonArchiveCodec.digestOf(legacy),
            expectedSeasonYear: seasonYear,
          );
        } catch (e) {
          throw GmCareerStorageException(
            'Corrupt legacy historical archive for slot "$slot" year $seasonYear: $e',
            e,
          );
        }
        return legacyArchive.careerId == effectiveCareerId;
      }
      return true;
    }
    return false;
  }

  @override
  Future<void> clearArchives({
    String slot = 'default',
    String? careerId,
  }) async {
    _validateCareerId(careerId);
    if (shouldThrowOnClear) {
      throw const GmCareerStorageException('Injected in-memory clear error');
    }
    if (careerId != null) {
      _archives.removeWhere((key, _) => key.$1 == slot && key.$2 == careerId);
    } else {
      _archives.removeWhere((key, _) => key.$1 == slot);
    }
  }
}

/// Narrow filesystem operations seam for deterministic durability fault injection.
@visibleForTesting
abstract interface class CareerStorageFileOps {
  Future<bool> exists(File file);
  Future<int> length(File file);
  Future<String> readAsString(File file);
  Future<void> writeAsString(File file, String contents, {bool flush = false});
  Future<void> rename(File source, String newPath);
  Future<void> copy(File source, String newPath);
  Future<void> delete(File file);
  Future<void> createParentDir(File file);
}

final class _DartCareerStorageFileOps implements CareerStorageFileOps {
  const _DartCareerStorageFileOps();

  @override
  Future<bool> exists(File file) => file.exists();

  @override
  Future<int> length(File file) => file.length();

  @override
  Future<String> readAsString(File file) => file.readAsString();

  @override
  Future<void> writeAsString(
    File file,
    String contents, {
    bool flush = false,
  }) => file.writeAsString(contents, flush: flush);

  @override
  Future<void> rename(File source, String newPath) => source.rename(newPath);

  @override
  Future<void> copy(File source, String newPath) => source.copy(newPath);

  @override
  Future<void> delete(File file) => file.delete();

  @override
  Future<void> createParentDir(File file) =>
      file.parent.create(recursive: true);
}

/// File-backed persistent storage for GM Career saves with validated recovery,
/// staged promotion, and strict isolation from M007 season saves.
class FileGmCareerStorage implements GmCareerStorage, GmCareerArchiveStorage {
  FileGmCareerStorage({
    this.filePath,
    this.directoryPath,
    @visibleForTesting CareerStorageFileOps? fileOps,
    @visibleForTesting
    Future<void> Function(ArchiveVerifyRequest)? verifyArchiveWorker,
    @visibleForTesting
    Future<ExistingArchiveClassification> Function(
      ExistingArchiveClassifyRequest,
    )?
    classifyArchiveWorker,
    @visibleForTesting Future<String> Function(String)? digestArchiveWorker,
    @visibleForTesting
    Future<List<ActiveCareerArchiveRef>?> Function(String)?
    extractActiveRefsWorker,
  }) : assert(
         filePath != null || directoryPath != null,
         'Either filePath or directoryPath must be provided',
       ),
       _fileOps = fileOps ?? const _DartCareerStorageFileOps(),
       _hasCustomWorkers =
           verifyArchiveWorker != null ||
           classifyArchiveWorker != null ||
           digestArchiveWorker != null ||
           extractActiveRefsWorker != null,
       _verifyArchiveWorker =
           verifyArchiveWorker ?? _defaultVerifyArchiveWorker,
       _classifyArchiveWorker =
           classifyArchiveWorker ?? _defaultClassifyArchiveWorker,
       _digestArchiveWorker =
           digestArchiveWorker ?? _defaultDigestArchiveWorker,
       _extractActiveRefsWorker =
           extractActiveRefsWorker ?? _defaultExtractActiveRefsWorker;

  final String? filePath;
  final String? directoryPath;
  final CareerStorageFileOps _fileOps;
  final bool _hasCustomWorkers;
  final Future<void> Function(ArchiveVerifyRequest) _verifyArchiveWorker;
  final Future<ExistingArchiveClassification> Function(
    ExistingArchiveClassifyRequest,
  )
  _classifyArchiveWorker;
  final Future<String> Function(String) _digestArchiveWorker;
  final Future<List<ActiveCareerArchiveRef>?> Function(String)
  _extractActiveRefsWorker;

  static Future<void> _defaultVerifyArchiveWorker(
    ArchiveVerifyRequest request,
  ) => compute(verifySeasonArchiveWorker, request);

  static Future<ExistingArchiveClassification> _defaultClassifyArchiveWorker(
    ExistingArchiveClassifyRequest request,
  ) => compute(classifyExistingArchiveWorker, request);

  static Future<String> _defaultDigestArchiveWorker(String archiveJson) =>
      compute(digestSeasonArchiveWorker, archiveJson);

  static Future<List<ActiveCareerArchiveRef>?> _defaultExtractActiveRefsWorker(
    String rawCareerJson,
  ) => compute(extractActiveCareerArchiveRefsWorker, rawCareerJson);

  static const List<Duration> _transientRetryDelays = [
    Duration(milliseconds: 15),
    Duration(milliseconds: 30),
    Duration(milliseconds: 60),
  ];

  static bool _isTransientLockError(FileSystemException e) {
    final code = e.osError?.errorCode;
    // Windows ERROR_SHARING_VIOLATION (32) and ERROR_LOCK_VIOLATION (33).
    return code == 32 || code == 33;
  }

  Future<T> _withTransientRetry<T>(Future<T> Function() operation) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await operation();
      } on FileSystemException catch (e) {
        if (!_isTransientLockError(e) ||
            attempt >= _transientRetryDelays.length) {
          rethrow;
        }
        await Future<void>.delayed(_transientRetryDelays[attempt]);
      }
    }
  }

  String resolvePath([String slot = 'default']) {
    _validateSlot(slot);
    if (filePath != null && slot == 'default') {
      return filePath!;
    }
    final base =
        directoryPath ?? (filePath != null ? File(filePath!).parent.path : '.');
    final fileName = slot == 'default'
        ? 'ballgorithm_gm_career.json'
        : 'ballgorithm_gm_career_$slot.json';
    return '$base/$fileName';
  }

  File _file(String slot) => File(resolvePath(slot));
  File _tempFile(String slot) => File('${resolvePath(slot)}.tmp');
  File _backupFile(String slot) => File('${resolvePath(slot)}.bak');
  File _corruptFile(String slot, int stamp) =>
      File('${resolvePath(slot)}.corrupt.$stamp');

  Future<bool> _isValidCareerJson(String content) async {
    if (content.trim().isEmpty) return false;
    if (!shouldUseIsolateForLargeDecode(content.length)) {
      try {
        GmCareerCodec.decode(content);
        return true;
      } catch (_) {
        return false;
      }
    }
    return compute(validateCareerJsonWorker, content);
  }

  Future<void> _quarantineIfPresent(File file, String slot) async {
    if (!await _fileOps.exists(file)) return;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final quarantine = _corruptFile(slot, stamp);
    try {
      await _withTransientRetry(() => _fileOps.rename(file, quarantine.path));
    } catch (_) {
      try {
        await _withTransientRetry(() => _fileOps.copy(file, quarantine.path));
        await _withTransientRetry(() => _fileOps.delete(file));
      } catch (_) {}
    }
  }

  /// Attempts to restore a [GmCareerCodec]-validated backup if the active save
  /// is missing, empty, or invalid. Never overwrites a valid active career.
  Future<String?> recoverBackup({String slot = 'default'}) async {
    final file = _file(slot);
    final backup = _backupFile(slot);
    if (await _fileOps.exists(file)) {
      try {
        final activeContent = await _fileOps.readAsString(file);
        if (await _isValidCareerJson(activeContent)) {
          return null;
        }
      } catch (_) {}
    }
    if (await _fileOps.exists(backup)) {
      try {
        final backupContent = await _fileOps.readAsString(backup);
        if (await _isValidCareerJson(backupContent)) {
          if (await _fileOps.exists(file)) {
            final activeContent = await _fileOps.readAsString(file);
            if (activeContent.trim().isNotEmpty) {
              await _quarantineIfPresent(file, slot);
            } else {
              await _withTransientRetry(() => _fileOps.delete(file));
            }
          }
          await _promoteActiveFile(backup, file);
          return backupContent;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<bool> hasSave({String slot = 'default'}) async {
    _validateSlot(slot);
    try {
      final file = _file(slot);
      if (await _fileOps.exists(file)) {
        return true;
      }
      final backup = _backupFile(slot);
      if (await _fileOps.exists(backup)) {
        return true;
      }
      final temp = _tempFile(slot);
      if (await _fileOps.exists(temp)) {
        return true;
      }
      return false;
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error checking career save: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error checking career save: $e',
        e,
      );
    }
  }

  @override
  Future<String?> read({String slot = 'default'}) async {
    try {
      final file = _file(slot);
      final temp = _tempFile(slot);

      if (await _fileOps.exists(file)) {
        final content = await _fileOps.readAsString(file);
        if (await _isValidCareerJson(content)) {
          return content;
        }

        // Active file is empty or fails career validation:
        // 1. Prefer validated backup (last known-good committed save).
        final recovered = await recoverBackup(slot: slot);
        if (recovered != null) {
          return recovered;
        }

        // 2. Fall back to validated temp only if no valid backup exists.
        if (await _fileOps.exists(temp)) {
          try {
            final tempContent = await _fileOps.readAsString(temp);
            if (await _isValidCareerJson(tempContent)) {
              if (content.trim().isNotEmpty) {
                await _quarantineIfPresent(file, slot);
              } else {
                await _withTransientRetry(() => _fileOps.delete(file));
              }
              await _promoteActiveFile(temp, file);
              return tempContent;
            }
          } catch (_) {}
        }

        // 3. Preserve non-empty active bytes (including legacy/corrupt fixtures)
        // or return empty string so caller treats it as corrupt/empty, not missing.
        return content;
      }

      // Active file does NOT exist.
      // Recovery check 1: validated backup exists.
      final recovered = await recoverBackup(slot: slot);
      if (recovered != null) {
        return recovered;
      }

      // Recovery check 2: validated temp exists.
      if (await _fileOps.exists(temp)) {
        try {
          final tempContent = await _fileOps.readAsString(temp);
          if (await _isValidCareerJson(tempContent)) {
            await _promoteActiveFile(temp, file);
            return tempContent;
          }
        } catch (_) {}
      }

      // If any save artifacts remain on disk when active is missing and none
      // are valid, surface an explicit storage error instead of presenting the
      // slot as genuinely empty.
      if (await _fileOps.exists(_backupFile(slot)) ||
          await _fileOps.exists(temp)) {
        throw GmCareerStorageException(
          'Save artifacts exist for slot "$slot" but no valid career could be recovered',
        );
      }

      // Genuinely missing save (active, backup, and temp are all absent).
      return null;
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error reading career save: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error reading career save: $e',
        e,
      );
    }
  }

  @override
  Future<void> write(String data, {String slot = 'default'}) async {
    final file = _file(slot);
    final temp = _tempFile(slot);
    final backup = _backupFile(slot);

    try {
      // 1. Ensure directory exists.
      await _fileOps.createParentDir(file);

      // 2. Write completely to temp file in same directory, flush, and verify.
      await _fileOps.writeAsString(temp, data, flush: true);
      if (!await _fileOps.exists(temp) || await _fileOps.length(temp) <= 0) {
        throw const GmCareerStorageException(
          'Staged career temp file is missing or empty after flush',
        );
      }

      // 3. Promote staged temp with backup preservation.
      final fileExists = await _fileOps.exists(file);
      if (fileExists) {
        var movedActiveToBackup = false;
        var preserveExistingValidBackup = false;
        if (await _fileOps.exists(backup)) {
          try {
            final backupContent = await _fileOps.readAsString(backup);
            final activeContent = await _fileOps.readAsString(file);
            if (await _isValidCareerJson(backupContent) &&
                !await _isValidCareerJson(activeContent)) {
              preserveExistingValidBackup = true;
            }
          } catch (_) {}
        }

        if (preserveExistingValidBackup) {
          await _withTransientRetry(() => _fileOps.delete(file));
        } else {
          await _promoteActiveFile(file, backup);
          movedActiveToBackup = true;
        }

        try {
          await _promoteActiveFile(temp, file);
          if (!await _fileOps.exists(file) ||
              await _fileOps.length(file) <= 0) {
            throw const GmCareerStorageException(
              'Promoted career save file is missing or empty',
            );
          }
          if (await _fileOps.exists(backup)) {
            try {
              await _withTransientRetry(() => _fileOps.delete(backup));
            } catch (_) {}
          }
        } catch (promoteError) {
          if (await _fileOps.exists(file)) {
            try {
              await _withTransientRetry(() => _fileOps.delete(file));
            } catch (_) {}
          }
          if ((movedActiveToBackup || preserveExistingValidBackup) &&
              await _fileOps.exists(backup)) {
            try {
              await _promoteActiveFile(backup, file);
            } catch (_) {}
          }
          throw GmCareerStorageException(
            'Failed to promote temp career save file: $promoteError',
            promoteError,
          );
        }
      } else {
        await _promoteActiveFile(temp, file);
        if (!await _fileOps.exists(file) || await _fileOps.length(file) <= 0) {
          throw const GmCareerStorageException(
            'Promoted career save file is missing or empty',
          );
        }
        if (await _fileOps.exists(backup)) {
          try {
            await _withTransientRetry(() => _fileOps.delete(backup));
          } catch (_) {}
        }
      }
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error writing career save: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error writing career save: $e',
        e,
      );
    }
  }

  /// Promotes [source] to [target] using bounded transient-lock retries.
  ///
  /// Deletes any existing [target] before rename on Windows; if rename fails,
  /// falls back to copy-then-delete and cleans up partial [target] on error.
  Future<void> _promoteActiveFile(File source, File target) async {
    if (await _fileOps.exists(target)) {
      await _withTransientRetry(() => _fileOps.delete(target));
    }
    try {
      await _withTransientRetry(() => _fileOps.rename(source, target.path));
    } on FileSystemException {
      try {
        await _withTransientRetry(() => _fileOps.copy(source, target.path));
        try {
          await _withTransientRetry(() => _fileOps.delete(source));
        } catch (_) {}
      } catch (copyError) {
        if (await _fileOps.exists(target)) {
          try {
            await _withTransientRetry(() => _fileOps.delete(target));
          } catch (_) {}
        }
        rethrow;
      }
    }
  }

  String _baseDirectory() =>
      directoryPath ?? (filePath != null ? File(filePath!).parent.path : '.');

  static final RegExp _validSlotPattern = RegExp(r'^[a-z0-9_-]+$');

  void _validateSlot(String slot) {
    if (!_validSlotPattern.hasMatch(slot)) {
      throw GmCareerStorageException('Invalid career save slot: "$slot"');
    }
  }

  /// Produces a fixed-length, filesystem-safe, collision-resistant key for
  /// [careerId] so arbitrary caller-supplied IDs cannot cause path traversal or
  /// case-insensitive collisions on Windows.
  static String encodeCareerKey(String careerId) {
    if (careerId.trim().isEmpty) {
      throw const GmCareerStorageException('Invalid empty careerId');
    }
    final digest = SeasonArchiveCodec.digestOf(careerId);
    return 'cid_${digest.substring(0, 32)}';
  }

  String resolveArchivePath(
    int seasonYear, [
    String slot = 'default',
    String? careerId,
  ]) {
    _validateSlot(slot);
    if (seasonYear < 1) {
      throw GmCareerStorageException('Invalid archive seasonYear: $seasonYear');
    }
    final base = _baseDirectory();
    if (careerId == null) {
      final fileName = slot == 'default'
          ? 'ballgorithm_gm_career_archive_y$seasonYear.json'
          : 'ballgorithm_gm_career_${slot}_archive_y$seasonYear.json';
      return '$base/$fileName';
    }
    final careerKey = encodeCareerKey(careerId);
    final fileName = slot == 'default'
        ? 'ballgorithm_gm_career_archive_${careerKey}_y$seasonYear.json'
        : 'ballgorithm_gm_career_${slot}_archive_${careerKey}_y$seasonYear.json';
    return '$base/$fileName';
  }

  String resolveReplacedBackupPath(String careerId, [String slot = 'default']) {
    _validateSlot(slot);
    final careerKey = encodeCareerKey(careerId);
    final base = _baseDirectory();
    final fileName = slot == 'default'
        ? 'ballgorithm_gm_career_replaced_$careerKey.json'
        : 'ballgorithm_gm_career_${slot}_replaced_$careerKey.json';
    return '$base/$fileName';
  }

  File _archiveFile(int seasonYear, String slot, {String? careerId}) =>
      File(resolveArchivePath(seasonYear, slot, careerId));

  File _archiveTempFile(int seasonYear, String slot, {String? careerId}) =>
      File('${resolveArchivePath(seasonYear, slot, careerId)}.tmp');

  File _replacedBackupFile(String careerId, String slot) =>
      File(resolveReplacedBackupPath(careerId, slot));

  File _replacedBackupTempFile(String careerId, String slot) =>
      File('${resolveReplacedBackupPath(careerId, slot)}.tmp');

  /// Safely replaces any existing active career in [slot] with [newCareerJson],
  /// first writing and verifying a career-scoped recoverable backup of the
  /// previous active career.
  Future<void> replaceActiveCareer(
    String newCareerJson, {
    String slot = 'default',
  }) async {
    _validateSlot(slot);
    if (!await _isValidCareerJson(newCareerJson)) {
      throw const GmCareerStorageException(
        'Cannot replace active career with invalid career payload',
      );
    }

    if (await hasSave(slot: slot)) {
      final previousRaw = await read(slot: slot);
      if (previousRaw == null ||
          previousRaw.trim().isEmpty ||
          !await _isValidCareerJson(previousRaw)) {
        throw GmCareerStorageException(
          'Cannot safely replace unreadable active career in slot "$slot"',
        );
      }
      final previousCareer = GmCareerCodec.decode(previousRaw);
      final backupFile = _replacedBackupFile(previousCareer.id, slot);
      final backupTemp = _replacedBackupTempFile(previousCareer.id, slot);
      try {
        await _fileOps.createParentDir(backupFile);
        await _fileOps.writeAsString(backupTemp, previousRaw, flush: true);
        if (!await _fileOps.exists(backupTemp) ||
            await _fileOps.length(backupTemp) <= 0) {
          throw const GmCareerStorageException(
            'Staged replacement backup file is missing or empty after flush',
          );
        }
        await _promoteActiveFile(backupTemp, backupFile);
        if (!await _fileOps.exists(backupFile)) {
          throw const GmCareerStorageException(
            'Promoted replacement backup file is missing',
          );
        }
        final verifiedRaw = await _fileOps.readAsString(backupFile);
        if (!await _isValidCareerJson(verifiedRaw)) {
          throw const GmCareerStorageException(
            'Replacement backup verification failed',
          );
        }
        final verifiedCareer = GmCareerCodec.decode(verifiedRaw);
        if (verifiedCareer.id != previousCareer.id) {
          throw GmCareerStorageException(
            'Replacement backup identity mismatch: expected '
            '"${previousCareer.id}", got "${verifiedCareer.id}"',
          );
        }
      } on FileSystemException catch (e) {
        throw GmCareerStorageException(
          'Failed to preserve previous career backup in slot "$slot": ${e.message}',
          e,
        );
      } catch (e) {
        if (e is GmCareerStorageException) rethrow;
        throw GmCareerStorageException(
          'Failed to preserve previous career backup in slot "$slot": $e',
          e,
        );
      } finally {
        if (await _fileOps.exists(backupTemp)) {
          try {
            await _withTransientRetry(() => _fileOps.delete(backupTemp));
          } catch (_) {}
        }
      }
    }

    await write(newCareerJson, slot: slot);
  }

  /// Reads and verifies the retained replacement backup for [careerId] in [slot].
  Future<String?> readReplacedCareerBackup({
    required String careerId,
    String slot = 'default',
  }) async {
    _validateSlot(slot);
    encodeCareerKey(careerId);
    try {
      final file = _replacedBackupFile(careerId, slot);
      if (!await _fileOps.exists(file)) {
        return null;
      }
      final raw = await _fileOps.readAsString(file);
      if (!await _isValidCareerJson(raw)) {
        throw GmCareerStorageException(
          'Retained backup for career "$careerId" in slot "$slot" is corrupt',
        );
      }
      final decoded = GmCareerCodec.decode(raw);
      if (decoded.id != careerId) {
        throw GmCareerStorageException(
          'Retained backup identity mismatch: expected "$careerId", got "${decoded.id}"',
        );
      }
      return raw;
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error reading replacement backup: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error reading replacement backup: $e',
        e,
      );
    }
  }

  /// Lists recoverable replaced career IDs preserved for [slot].
  Future<List<String>> listReplacedCareerIds({String slot = 'default'}) async {
    _validateSlot(slot);
    final dir = Directory(_baseDirectory());
    if (!await dir.exists()) return const [];
    final prefix = slot == 'default'
        ? 'ballgorithm_gm_career_replaced_cid_'
        : 'ballgorithm_gm_career_${slot}_replaced_cid_';
    final ids = <String>[];
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.startsWith(prefix) || !name.endsWith('.json')) continue;
      try {
        final raw = await _fileOps.readAsString(entity);
        if (await _isValidCareerJson(raw)) {
          ids.add(GmCareerCodec.decode(raw).id);
        }
      } catch (_) {}
    }
    ids.sort();
    return ids;
  }

  /// Restores a retained replacement backup for [careerId] into [slot].
  ///
  /// If a different valid active career currently occupies [slot], it is first
  /// preserved via [replaceActiveCareer].
  Future<void> restoreReplacedCareer({
    required String careerId,
    String slot = 'default',
  }) async {
    final backupJson = await readReplacedCareerBackup(
      careerId: careerId,
      slot: slot,
    );
    if (backupJson == null) {
      throw GmCareerStorageException(
        'No recoverable backup found for career "$careerId" in slot "$slot"',
      );
    }
    if (await hasSave(slot: slot)) {
      final currentRaw = await read(slot: slot);
      if (currentRaw != null &&
          currentRaw.trim().isNotEmpty &&
          await _isValidCareerJson(currentRaw)) {
        final current = GmCareerCodec.decode(currentRaw);
        if (current.id != careerId) {
          await replaceActiveCareer(backupJson, slot: slot);
          return;
        }
      }
    }
    await write(backupJson, slot: slot);
  }

  Future<File> _nextArchiveQuarantineFile(int seasonYear, String slot) async {
    final basePath = resolveArchivePath(seasonYear, slot);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    var candidate = File('$basePath.corrupt.$stamp');
    var counter = 0;
    while (await _fileOps.exists(candidate)) {
      counter++;
      candidate = File('$basePath.corrupt.$stamp.$counter');
    }
    return candidate;
  }

  Future<List<ActiveCareerArchiveRef>?>
  _readValidActiveCareerArchiveRefsForSlot(
    String slot, {
    Future<List<ActiveCareerArchiveRef>?> Function(String)? extractRefs,
  }) async {
    final extractor = extractRefs ?? _extractActiveRefsWorker;
    final file = _file(slot);
    if (await _fileOps.exists(file)) {
      final raw = await _fileOps.readAsString(file);
      if (raw.trim().isNotEmpty) {
        final refs = await extractor(raw);
        if (refs != null) return refs;
      }
    }
    final backup = _backupFile(slot);
    if (await _fileOps.exists(backup)) {
      final raw = await _fileOps.readAsString(backup);
      if (raw.trim().isNotEmpty) {
        final refs = await extractor(raw);
        if (refs != null) return refs;
      }
    }
    return null;
  }

  Future<void> _quarantineArchiveFile(
    File file, {
    required int seasonYear,
    required String slot,
  }) async {
    final quarantine = await _nextArchiveQuarantineFile(seasonYear, slot);
    try {
      await _withTransientRetry(() => _fileOps.rename(file, quarantine.path));
    } on FileSystemException {
      await _withTransientRetry(() => _fileOps.copy(file, quarantine.path));
      await _withTransientRetry(() => _fileOps.delete(file));
    }
    if (await _fileOps.exists(file) || !await _fileOps.exists(quarantine)) {
      throw GmCareerStorageException(
        'Failed to quarantine corrupt archive for slot "$slot" year $seasonYear',
      );
    }
  }

  Future<void> _promoteArchiveFile(File source, File target) async {
    if (await _fileOps.exists(target)) {
      throw GmCareerStorageException(
        'Refusing to overwrite existing archive destination: ${target.path}',
      );
    }
    try {
      await _withTransientRetry(() => _fileOps.rename(source, target.path));
    } on FileSystemException {
      try {
        await _withTransientRetry(() => _fileOps.copy(source, target.path));
        try {
          await _withTransientRetry(() => _fileOps.delete(source));
        } catch (_) {}
      } catch (copyError) {
        if (await _fileOps.exists(target)) {
          try {
            await _withTransientRetry(() => _fileOps.delete(target));
          } catch (_) {}
        }
        rethrow;
      }
    }
  }

  @override
  Future<void> writeArchive({
    required int seasonYear,
    required String archiveJson,
    required String expectedDigest,
    String slot = 'default',
    String? careerId,
  }) async {
    ArchiveWorkerSession? session;
    try {
      resolveArchivePath(seasonYear, slot, careerId);

      if (!_hasCustomWorkers && !kIsWeb) {
        session = await ArchiveWorkerSession.start();
      }
      final verifyFn = session != null
          ? session.verifyArchive
          : _verifyArchiveWorker;
      final extractRefsFn = session != null
          ? session.extractActiveRefs
          : _extractActiveRefsWorker;
      final classifyFn = session != null
          ? session.classifyExisting
          : _classifyArchiveWorker;
      final digestFn = session != null
          ? session.digestArchive
          : _digestArchiveWorker;

      // 1. Validate full incoming SeasonArchive (including SHA-256 digest) off main isolate before touching disk.
      try {
        await verifyFn(
          ArchiveVerifyRequest(
            archiveJson: archiveJson,
            expectedDigest: expectedDigest,
            expectedSeasonYear: seasonYear,
            expectedCareerId: careerId,
          ),
        );
      } catch (e) {
        throw GmCareerStorageException(
          'Invalid incoming season archive for slot "$slot" year $seasonYear: $e',
          e,
        );
      }

      // 2. Verify active career history digest if present in slot.
      final activeRefs = await _readValidActiveCareerArchiveRefsForSlot(
        slot,
        extractRefs: extractRefsFn,
      );
      if (activeRefs != null) {
        for (final record in activeRefs) {
          if (record.seasonYear == seasonYear &&
              record.archiveDigest != expectedDigest) {
            throw GmCareerStorageException(
              'Active career in slot "$slot" references a different archive '
              'digest for year $seasonYear',
            );
          }
        }
      }

      final file = _archiveFile(seasonYear, slot, careerId: careerId);
      final temp = _archiveTempFile(seasonYear, slot, careerId: careerId);
      await _fileOps.createParentDir(file);

      // 3. Classify existing destination archive off main isolate.
      if (await _fileOps.exists(file)) {
        final existing = await _fileOps.readAsString(file);
        final classification = await classifyFn(
          ExistingArchiveClassifyRequest(
            existingJson: existing,
            expectedDigest: expectedDigest,
            expectedSeasonYear: seasonYear,
          ),
        );
        if (classification.matchesExpected) {
          if (await _fileOps.exists(temp)) {
            await _withTransientRetry(() => _fileOps.delete(temp));
          }
          return;
        }

        if (classification.isStructurallyValid) {
          throw GmCareerStorageException(
            'Conflicting historical archive already exists for slot "$slot" '
            'year $seasonYear (career "${classification.careerId}")',
          );
        }

        // Corrupt/partial archive: quarantine with evidence preservation.
        await _quarantineArchiveFile(file, seasonYear: seasonYear, slot: slot);
      } else if (careerId != null) {
        // 3b. Check legacy slot/year archive for matching career ownership.
        final legacyFile = _archiveFile(seasonYear, slot);
        if (await _fileOps.exists(legacyFile)) {
          final legacyRaw = await _fileOps.readAsString(legacyFile);
          final legacyClassification = await classifyFn(
            ExistingArchiveClassifyRequest(
              existingJson: legacyRaw,
              expectedDigest: expectedDigest,
              expectedSeasonYear: seasonYear,
            ),
          );
          if (legacyClassification.matchesExpected) {
            // Verified non-destructive promotion into career-scoped archive path.
            await _stageVerifyAndPromoteArchive(
              temp: temp,
              target: file,
              archiveJson: legacyRaw,
              expectedDigest: expectedDigest,
              digestFn: digestFn,
            );
            return;
          }
          if (legacyClassification.isStructurallyValid &&
              legacyClassification.careerId == careerId) {
            throw GmCareerStorageException(
              'Conflicting historical archive already exists for slot "$slot" '
              'year $seasonYear (career "${legacyClassification.careerId}")',
            );
          }
          // Foreign or corrupt legacy archive is left untouched on disk.
        }
      }

      // 4. Stage, flush, verify, and promote without deleting a valid target.
      await _stageVerifyAndPromoteArchive(
        temp: temp,
        target: file,
        archiveJson: archiveJson,
        expectedDigest: expectedDigest,
        digestFn: digestFn,
      );
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error writing season archive: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error writing season archive: $e',
        e,
      );
    } finally {
      await session?.close();
    }
  }

  Future<void> _stageVerifyAndPromoteArchive({
    required File temp,
    required File target,
    required String archiveJson,
    required String expectedDigest,
    required Future<String> Function(String) digestFn,
  }) async {
    if (await _fileOps.exists(temp)) {
      await _withTransientRetry(() => _fileOps.delete(temp));
    }
    try {
      await _fileOps.writeAsString(temp, archiveJson, flush: true);
      if (!await _fileOps.exists(temp) || await _fileOps.length(temp) <= 0) {
        throw const GmCareerStorageException(
          'Staged archive temp file is missing or empty after flush',
        );
      }
      final stagedContent = await _fileOps.readAsString(temp);
      if (await digestFn(stagedContent) != expectedDigest) {
        throw const GmCareerStorageException(
          'Staged archive temp file digest mismatch after flush',
        );
      }

      await _promoteArchiveFile(temp, target);

      if (!await _fileOps.exists(target)) {
        throw const GmCareerStorageException(
          'Promoted season archive file is missing',
        );
      }
      final promotedContent = await _fileOps.readAsString(target);
      if (await digestFn(promotedContent) != expectedDigest) {
        throw const GmCareerStorageException(
          'Promoted season archive digest verification failed',
        );
      }
    } finally {
      if (await _fileOps.exists(temp)) {
        try {
          await _withTransientRetry(() => _fileOps.delete(temp));
        } catch (_) {}
      }
    }
  }

  Future<String?> _readMatchingLegacyArchive({
    required int seasonYear,
    required String slot,
    required String careerId,
  }) async {
    final legacyFile = _archiveFile(seasonYear, slot);
    if (!await _fileOps.exists(legacyFile)) {
      return null;
    }
    final legacyRaw = await _fileOps.readAsString(legacyFile);
    if (legacyRaw.trim().isEmpty) {
      throw GmCareerStorageException(
        'Corrupt legacy historical archive for slot "$slot" year $seasonYear',
      );
    }
    final classification = await _classifyArchiveWorker(
      ExistingArchiveClassifyRequest(
        existingJson: legacyRaw,
        expectedDigest: '',
        expectedSeasonYear: seasonYear,
      ),
    );
    if (!classification.isStructurallyValid) {
      throw GmCareerStorageException(
        'Corrupt legacy historical archive for slot "$slot" year $seasonYear',
      );
    }
    if (classification.careerId == careerId) {
      return legacyRaw;
    }
    return null;
  }

  Future<String?> _readActiveCareerIdForSlot(String slot) async {
    final file = _file(slot);
    if (await _fileOps.exists(file)) {
      try {
        final raw = await _fileOps.readAsString(file);
        if (raw.trim().isNotEmpty && await _isValidCareerJson(raw)) {
          return GmCareerCodec.decode(raw).id;
        }
      } catch (_) {}
    }
    final backup = _backupFile(slot);
    if (await _fileOps.exists(backup)) {
      try {
        final raw = await _fileOps.readAsString(backup);
        if (raw.trim().isNotEmpty && await _isValidCareerJson(raw)) {
          return GmCareerCodec.decode(raw).id;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<String?> readArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  }) async {
    try {
      final effectiveCareerId =
          careerId ?? await _readActiveCareerIdForSlot(slot);
      if (effectiveCareerId != null) {
        final scopedFile = _archiveFile(
          seasonYear,
          slot,
          careerId: effectiveCareerId,
        );
        if (await _fileOps.exists(scopedFile)) {
          return await _fileOps.readAsString(scopedFile);
        }
        return await _readMatchingLegacyArchive(
          seasonYear: seasonYear,
          slot: slot,
          careerId: effectiveCareerId,
        );
      }
      final legacyFile = _archiveFile(seasonYear, slot);
      if (await _fileOps.exists(legacyFile)) {
        return await _fileOps.readAsString(legacyFile);
      }
      return null;
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error reading season archive: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error reading season archive: $e',
        e,
      );
    }
  }

  @override
  Future<bool> hasArchive({
    required int seasonYear,
    String slot = 'default',
    String? careerId,
  }) async {
    resolveArchivePath(seasonYear, slot, careerId);
    try {
      final effectiveCareerId =
          careerId ?? await _readActiveCareerIdForSlot(slot);
      if (effectiveCareerId != null) {
        final scopedFile = _archiveFile(
          seasonYear,
          slot,
          careerId: effectiveCareerId,
        );
        if (await _fileOps.exists(scopedFile)) {
          return true;
        }
        final legacy = await _readMatchingLegacyArchive(
          seasonYear: seasonYear,
          slot: slot,
          careerId: effectiveCareerId,
        );
        return legacy != null;
      }
      final legacyFile = _archiveFile(seasonYear, slot);
      return await _fileOps.exists(legacyFile);
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error checking season archive: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error checking season archive: $e',
        e,
      );
    }
  }

  @override
  Future<void> clearArchives({
    String slot = 'default',
    String? careerId,
  }) async {
    try {
      _validateSlot(slot);
      final dir = Directory(_baseDirectory());
      if (!await dir.exists()) return;
      final RegExp pattern;
      if (careerId != null) {
        final careerKey = encodeCareerKey(careerId);
        pattern = slot == 'default'
            ? RegExp(
                '^ballgorithm_gm_career_archive_${RegExp.escape(careerKey)}_y\\d+\\.json(\\.tmp)?\$',
              )
            : RegExp(
                '^ballgorithm_gm_career_${RegExp.escape(slot)}_archive_${RegExp.escape(careerKey)}_y\\d+\\.json(\\.tmp)?\$',
              );
      } else {
        pattern = slot == 'default'
            ? RegExp(
                r'^ballgorithm_gm_career_archive_(?:cid_[0-9a-f]{32}_)?y\d+\.json(\.tmp)?$',
              )
            : RegExp(
                '^ballgorithm_gm_career_${RegExp.escape(slot)}_archive_(?:cid_[0-9a-f]{32}_)?y\\d+\\.json(\\.tmp)?\$',
              );
      }
      await for (final entity in dir.list()) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (pattern.hasMatch(name)) {
            await entity.delete();
          }
        }
      }
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error clearing season archives: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error clearing season archives: $e',
        e,
      );
    }
  }

  @override
  Future<void> clear({String slot = 'default'}) async {
    try {
      final file = _file(slot);
      final temp = _tempFile(slot);
      final backup = _backupFile(slot);

      if (await file.exists()) {
        await file.delete();
      }
      if (await backup.exists()) {
        await backup.delete();
      }
      if (await temp.exists()) {
        await temp.delete();
      }
      await clearArchives(slot: slot);
    } on FileSystemException catch (e) {
      throw GmCareerStorageException(
        'File system error clearing career save: ${e.message}',
        e,
      );
    } catch (e) {
      if (e is GmCareerStorageException) rethrow;
      throw GmCareerStorageException(
        'Unexpected error clearing career save: $e',
        e,
      );
    }
  }
}
