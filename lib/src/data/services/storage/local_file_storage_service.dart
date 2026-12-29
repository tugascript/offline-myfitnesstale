// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef DirectoryProvider = Future<Directory> Function();
typedef BackupExclusionHandler = Future<void> Function(FileSystemEntity entity);
typedef FileExportHandler = Future<bool> Function(File file);
typedef FileImportHandler = Future<bool> Function(File destinationFile);
typedef BackupFileImportHandler = Future<String?> Function(
  File destinationFile,
);

enum ImportFileStorageError { empty, tooLarge }

final class ImportFileStorageException implements Exception {
  final ImportFileStorageError type;
  final String message;

  const ImportFileStorageException(this.type, this.message);

  @override
  String toString() => 'ImportFileStorageException($type): $message';
}

final class StagedImportFile {
  final File file;
  final String originalFileName;

  const StagedImportFile({required this.file, required this.originalFileName});
}

final class LocalFileStorageService {
  static const String picturesFolderName = 'pictures';
  static const String exportsFolderName = 'exports';
  static const String importsFolderName = 'imports';
  static const String crashLogsFolderName = 'crash_logs';
  static const MethodChannel _backupExclusionChannel = MethodChannel(
    'myfitnesstale/storage_backup_exclusion',
  );
  static const MethodChannel _fileExportChannel = MethodChannel(
    'myfitnesstale/file_export',
  );
  static const MethodChannel _fileImportChannel = MethodChannel(
    'myfitnesstale/file_import',
  );
  static final Logger _logger = Logger('LocalFileStorageService');
  static final Random _random = Random();

  final DirectoryProvider _directoryProvider;
  final bool _usesDefaultDirectoryProvider;
  final BackupExclusionHandler? _backupExclusionHandler;
  final FileExportHandler? _fileExportHandler;
  final FileImportHandler? _fileImportHandler;
  final BackupFileImportHandler? _backupFileImportHandler;

  static String? _cachedDefaultPicturesPath;

  const LocalFileStorageService({
    DirectoryProvider? directoryProvider,
    this._backupExclusionHandler,
    this._fileExportHandler,
    this._fileImportHandler,
    this._backupFileImportHandler,
  }) : _usesDefaultDirectoryProvider = directoryProvider == null,
       _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory;

  factory LocalFileStorageService.create({
    DirectoryProvider? directoryProvider,
    BackupExclusionHandler? backupExclusionHandler,
    FileExportHandler? fileExportHandler,
    FileImportHandler? fileImportHandler,
    BackupFileImportHandler? backupFileImportHandler,
  }) => LocalFileStorageService(
    directoryProvider: directoryProvider,
    backupExclusionHandler: backupExclusionHandler,
    fileExportHandler: fileExportHandler,
    fileImportHandler: fileImportHandler,
    backupFileImportHandler: backupFileImportHandler,
  );

  static final Set<String> _excludedDirs = <String>{};

  Future<void> _excludeEntityFromBackup(FileSystemEntity entity) async {
    final handler = _backupExclusionHandler;
    if (handler != null) {
      await handler(entity);
      return;
    }

    if (!Platform.isIOS) {
      return;
    }

    if (_excludedDirs.contains(entity.path) ||
        (entity is File && _excludedDirs.contains(entity.parent.path))) {
      return;
    }

    try {
      await _backupExclusionChannel.invokeMethod<void>(
        'excludeFromBackup',
        <String, String>{'path': entity.path},
      );
      if (entity is Directory) {
        _excludedDirs.add(entity.path);
      }
    } on MissingPluginException catch (e) {
      _logger.warning(
        'Backup exclusion channel unavailable for ${entity.path}',
        e,
      );
      rethrow;
    }
  }

  Future<Directory> getPicturesDirectory() async {
    if (_usesDefaultDirectoryProvider && _cachedDefaultPicturesPath != null) {
      return Directory(_cachedDefaultPicturesPath!);
    }
    final baseDir = await _directoryProvider();
    final picturesDir = Directory(p.join(baseDir.path, picturesFolderName));
    if (!await picturesDir.exists()) {
      await picturesDir.create(recursive: true);
    }
    if (_usesDefaultDirectoryProvider) {
      _cachedDefaultPicturesPath = p.normalize(p.absolute(picturesDir.path));
    }
    return picturesDir;
  }

  /// Returns `<appDocs>/crash_logs/` and marks it excluded from iOS backups
  /// via `NSURLIsExcludedFromBackupKey` (Android excludes it in XML rules).
  Future<Directory> getCrashLogsDirectory() async {
    final baseDir = await _directoryProvider();
    final logsDir = Directory(p.join(baseDir.path, crashLogsFolderName));
    if (!await logsDir.exists()) {
      await logsDir.create(recursive: true);
    }
    await _excludeEntityFromBackup(logsDir);
    return logsDir;
  }

  Future<Directory> getExportsDirectory({String? subDirectory}) async {
    final baseDir = await _directoryProvider();
    final exportsDir = Directory(p.join(baseDir.path, exportsFolderName));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    await _excludeEntityFromBackup(exportsDir);
    if (subDirectory == null) {
      return exportsDir;
    }
    if (subDirectory.isEmpty ||
        subDirectory.contains('/') ||
        subDirectory.contains('\\') ||
        subDirectory.contains('..')) {
      throw ArgumentError.value(
        subDirectory,
        'subDirectory',
        'Must be a non-empty single path segment without path separators or ".."',
      );
    }
    final targetDir = Directory(p.join(exportsDir.path, subDirectory));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    await _excludeEntityFromBackup(targetDir);
    return targetDir;
  }

  Future<Directory> getImportsDirectory() async {
    final baseDir = await _directoryProvider();
    final importsDir = Directory(p.join(baseDir.path, importsFolderName));
    if (!await importsDir.exists()) {
      await importsDir.create(recursive: true);
    }
    await _excludeEntityFromBackup(importsDir);
    return importsDir;
  }

  String _buildUniqueFileName({
    required String prefix,
    required String fallbackPrefix,
    required String extension,
    String fallbackExtension = '',
  }) {
    final rawCleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final cleanPrefix = rawCleanPrefix.isEmpty
        ? fallbackPrefix
        : rawCleanPrefix;
    final cleanExt = extension.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final resolvedExt = cleanExt.isEmpty
        ? fallbackExtension
        : cleanExt.toLowerCase();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    return '${cleanPrefix}_${timestamp}_$suffix.$resolvedExt';
  }

  String _legacyJsonFileName(File stagedFile) =>
      p.setExtension(p.basename(stagedFile.path), '.json');

  Future<void> deleteFileQuietly(File file, String description) async {
    if (!await file.exists()) {
      return;
    }
    try {
      await file.delete();
    } catch (deleteError, st) {
      _logger.warning('Failed to clean up $description', deleteError, st);
    }
  }

  Future<File> _stageExportFile({
    required String prefix,
    required String fallbackPrefix,
    required String extension,
    String fallbackExtension = '',
    required String cleanupLabel,
    String? subDirectory,
    required Future<void> Function(File file, String fileName) writeFile,
  }) async {
    final fileName = _buildUniqueFileName(
      prefix: prefix,
      fallbackPrefix: fallbackPrefix,
      extension: extension,
      fallbackExtension: fallbackExtension,
    );

    final exportsDir = await getExportsDirectory(subDirectory: subDirectory);
    final file = File(p.join(exportsDir.path, fileName));
    try {
      await writeFile(file, fileName);
      await _excludeEntityFromBackup(file);
    } catch (_) {
      await deleteFileQuietly(file, '$cleanupLabel $fileName');
      rethrow;
    }
    return file;
  }

  Future<File?> pickImportJsonFile({
    String prefix = 'my_fitness_tale_import',
  }) async {
    final staged = await pickImportBackupFile(
      prefix: prefix,
      defaultExtension: 'json',
    );
    return staged?.file;
  }

  /// Prompts the user to pick a backup file (`.emftbackup`, `.umftbackup`,
  /// `.json`, or `.db`), stages it under `<appDocs>/imports/` with OS backup
  /// exclusion, and returns both the staged file and the original picked
  /// filename so callers can strictly validate the original extension alongside
  /// headers.
  Future<StagedImportFile?> pickImportBackupFile({
    String prefix = 'my_fitness_tale_import',
    String defaultExtension = 'import',
  }) async {
    final fileName = _buildUniqueFileName(
      prefix: prefix,
      fallbackPrefix: 'my_fitness_tale_import',
      extension: defaultExtension,
    );

    final importsDir = await getImportsDirectory();
    final stagedFile = File(p.join(importsDir.path, fileName));

    try {
      String? originalFileName;
      final backupHandler = _backupFileImportHandler;
      final legacyHandler = _fileImportHandler;
      if (backupHandler != null) {
        originalFileName = await backupHandler(stagedFile);
      } else if (legacyHandler != null) {
        if (await legacyHandler(stagedFile)) {
          originalFileName = _legacyJsonFileName(stagedFile);
        }
      } else if (Platform.isAndroid || Platform.isIOS) {
        final Object? result = await _fileImportChannel.invokeMethod<Object?>(
          'pickImportFile',
          <String, String>{'destinationPath': stagedFile.path},
        );
        if (result is String && result.trim().isNotEmpty) {
          originalFileName = result.trim();
        } else if (result == true) {
          originalFileName = _legacyJsonFileName(stagedFile);
        }
      } else {
        throw UnsupportedError(
          'Interactive file import picker is only supported on Android and iOS.',
        );
      }

      if (originalFileName == null) {
        if (await stagedFile.exists()) {
          await stagedFile.delete();
        }
        return null;
      }

      if (!await stagedFile.exists()) {
        throw StateError('Selected import file is missing.');
      }
      if (await stagedFile.length() == 0) {
        throw const ImportFileStorageException(
          ImportFileStorageError.empty,
          'Selected backup file is empty',
        );
      }

      await _excludeEntityFromBackup(stagedFile);
      _logger.info(
        'Staged import file $fileName (original: $originalFileName, ${await stagedFile.length()} bytes)',
      );
      return StagedImportFile(
        file: stagedFile,
        originalFileName: originalFileName,
      );
    } on PlatformException catch (e) {
      await deleteFileQuietly(stagedFile, 'staged import file $fileName');
      if (e.code == 'IMPORT_FILE_TOO_LARGE' ||
          (e.message?.toLowerCase().contains('maximum supported size') ??
              false)) {
        throw const ImportFileStorageException(
          ImportFileStorageError.tooLarge,
          'Backup file exceeds maximum supported size',
        );
      }
      rethrow;
    } catch (_) {
      await deleteFileQuietly(stagedFile, 'staged import file $fileName');
      rethrow;
    }
  }

  Future<void> cleanupImportFiles({Directory? directory}) async {
    try {
      final importsDir = directory ?? await getImportsDirectory();
      if (!await importsDir.exists()) {
        return;
      }
      await for (final entity in importsDir.list()) {
        if (entity is! File) continue;
        await entity.delete();
      }
    } catch (e, st) {
      _logger.warning('Failed to clean up import files', e, st);
    }
  }

  Future<File> stageExportFileWith(
    Future<void> Function(String outputPath) writer, {
    required String extension,
    String prefix = 'my_fitness_tale_backup',
    String? subDirectory,
  }) => _stageExportFile(
    prefix: prefix,
    fallbackPrefix: 'my_fitness_tale_backup',
    extension: extension,
    fallbackExtension: 'umftbackup',
    cleanupLabel: 'staged export file',
    subDirectory: subDirectory,
    writeFile: (file, _) => writer(file.path),
  );

  Future<File> saveExportBytes(
    Uint8List bytes, {
    required String extension,
    String prefix = 'my_fitness_tale_backup',
  }) async {
    final file = await _stageExportFile(
      prefix: prefix,
      fallbackPrefix: 'my_fitness_tale_backup',
      extension: extension,
      fallbackExtension: 'emftbackup',
      cleanupLabel: 'partial export file',
      writeFile: (file, _) => file.writeAsBytes(bytes, flush: true),
    );
    _logger.info(
      'Saved export backup to ${p.basename(file.path)} (${bytes.length} bytes)',
    );
    return file;
  }

  Future<File> saveExportJson(
    String jsonContent, {
    String prefix = 'my_fitness_tale_export',
  }) async {
    final file = await _stageExportFile(
      prefix: prefix,
      fallbackPrefix: 'my_fitness_tale_export',
      extension: 'json',
      cleanupLabel: 'partial export file',
      writeFile: (file, _) => file.writeAsString(jsonContent, flush: true),
    );
    _logger.info(
      'Saved export JSON to ${p.basename(file.path)} (${jsonContent.length} chars)',
    );
    return file;
  }

  Future<File> saveExportSnapshot(
    Future<void> Function(String destinationPath) writeSnapshot, {
    String prefix = 'my_fitness_tale_snapshot',
  }) async {
    final file = await _stageExportFile(
      prefix: prefix,
      fallbackPrefix: 'my_fitness_tale_snapshot',
      extension: 'db',
      cleanupLabel: 'partial snapshot export file',
      writeFile: (file, fileName) async {
        await writeSnapshot(file.path);
        if (!await file.exists() || await file.length() == 0) {
          throw StateError('Snapshot file was not created: $fileName');
        }
      },
    );
    final sizeBytes = await file.length();
    _logger.info(
      'Saved export database snapshot to ${p.basename(file.path)} ($sizeBytes bytes)',
    );
    return file;
  }

  bool get usesExternalExportFlow =>
      _fileExportHandler != null || Platform.isAndroid || Platform.isIOS;

  Future<bool> presentExportFile(
    File file, {
    String mimeType = 'application/json',
  }) async {
    final handler = _fileExportHandler;
    if (handler != null) {
      return await handler(file);
    }

    if (!Platform.isAndroid && !Platform.isIOS) {
      return true;
    }

    final saved = await _fileExportChannel.invokeMethod<bool>(
      'saveExportFile',
      <String, String>{
        'path': file.path,
        'fileName': p.basename(file.path),
        'mimeType': mimeType,
      },
    );
    return saved ?? false;
  }

  Future<void> cleanupExportFiles({
    File? keepFile,
    Directory? directory,
  }) async {
    try {
      final exportsDir =
          directory ?? keepFile?.parent ?? await getExportsDirectory();
      if (!await exportsDir.exists()) {
        return;
      }
      final keepPath = keepFile != null
          ? p.normalize(p.absolute(keepFile.path))
          : null;

      await for (final entity in exportsDir.list()) {
        if (entity is! File) continue;
        final entityPath = p.normalize(p.absolute(entity.path));
        if (keepPath != null && entityPath == keepPath) {
          continue;
        }
        await entity.delete();
      }
    } catch (e, st) {
      _logger.warning('Failed to clean up export files', e, st);
    }
  }

  Future<String> savePictureBytes(
    Uint8List bytes, {
    String extension = 'jpg',
    String prefix = 'picture',
  }) async {
    final fileName = _buildUniqueFileName(
      prefix: prefix,
      fallbackPrefix: 'picture',
      extension: extension,
      fallbackExtension: 'jpg',
    );

    final picturesDir = await getPicturesDirectory();
    final file = File(p.join(picturesDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    _logger.info('Saved picture bytes to $fileName (${bytes.length} bytes)');
    return fileName;
  }

  /// Synchronously resolves [uri] against the cached default pictures root.
  /// Returns `null` when the cache is cold, a custom `directoryProvider` is
  /// injected, [uri] is blank, or [uri] escapes the pictures directory.
  File? resolvePictureFileSync(String uri) {
    if (!_usesDefaultDirectoryProvider) {
      return null;
    }
    final picturesRoot = _cachedDefaultPicturesPath;
    if (picturesRoot == null) {
      return null;
    }
    final trimmed = uri.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final resolvedPath = p.isAbsolute(trimmed)
        ? p.normalize(trimmed)
        : p.normalize(p.join(picturesRoot, trimmed));
    if (!p.isWithin(picturesRoot, resolvedPath)) {
      _logger.warning('Rejected picture path outside storage root: $uri');
      return null;
    }
    return File(resolvedPath);
  }

  Future<File?> resolvePictureFile(String uri) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    try {
      final picturesDir = await getPicturesDirectory();
      final picturesRoot = p.normalize(p.absolute(picturesDir.path));
      final resolvedPath = p.isAbsolute(trimmed)
          ? p.normalize(trimmed)
          : p.normalize(p.join(picturesRoot, trimmed));
      if (!p.isWithin(picturesRoot, resolvedPath)) {
        _logger.warning('Rejected picture path outside storage root: $uri');
        return null;
      }

      return File(resolvedPath);
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> pictureExists(String uri) async {
    final file = await resolvePictureFile(uri);
    if (file == null) return false;
    return file.exists();
  }

  Future<bool> deletePicture(String uri, {bool rethrowErrors = false}) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) {
      return false;
    }

    try {
      final picturesDir = await getPicturesDirectory();
      final picturesRoot = p.normalize(p.absolute(picturesDir.path));
      final file = await resolvePictureFile(trimmed);
      if (file == null) {
        return false;
      }

      final filePath = p.normalize(p.absolute(file.path));
      if (!p.isWithin(picturesRoot, filePath) || !await file.exists()) {
        return false;
      }

      await file.delete();
      _logger.info('Deleted local picture: $trimmed');
      return true;
    } on MissingPluginException {
      if (rethrowErrors) rethrow;
      return false;
    } catch (e, st) {
      _logger.warning('Failed to delete local picture: $trimmed', e, st);
      if (rethrowErrors) rethrow;
      return false;
    }
  }
}
