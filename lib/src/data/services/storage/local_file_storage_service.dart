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

final class LocalFileStorageService {
  static const String picturesFolderName = 'pictures';
  static const String exportsFolderName = 'exports';
  static const String importsFolderName = 'imports';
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
  final BackupExclusionHandler? _backupExclusionHandler;
  final FileExportHandler? _fileExportHandler;
  final FileImportHandler? _fileImportHandler;

  const LocalFileStorageService({
    DirectoryProvider? directoryProvider,
    this._backupExclusionHandler,
    this._fileExportHandler,
    this._fileImportHandler,
  }) : _directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory;

  factory LocalFileStorageService.create({
    DirectoryProvider? directoryProvider,
    BackupExclusionHandler? backupExclusionHandler,
    FileExportHandler? fileExportHandler,
    FileImportHandler? fileImportHandler,
  }) => LocalFileStorageService(
    directoryProvider: directoryProvider,
    backupExclusionHandler: backupExclusionHandler,
    fileExportHandler: fileExportHandler,
    fileImportHandler: fileImportHandler,
  );

  Future<void> _excludeEntityFromBackup(FileSystemEntity entity) async {
    final handler = _backupExclusionHandler;
    if (handler != null) {
      await handler(entity);
      return;
    }

    if (!Platform.isIOS) {
      return;
    }

    try {
      await _backupExclusionChannel.invokeMethod<void>(
        'excludeFromBackup',
        <String, String>{'path': entity.path},
      );
    } on MissingPluginException catch (e) {
      _logger.warning(
        'Backup exclusion channel unavailable for ${entity.path}',
        e,
      );
      rethrow;
    }
  }

  Future<Directory> getPicturesDirectory() async {
    final baseDir = await _directoryProvider();
    final picturesDir = Directory(p.join(baseDir.path, picturesFolderName));
    if (!await picturesDir.exists()) {
      await picturesDir.create(recursive: true);
    }
    return picturesDir;
  }

  Future<Directory> getExportsDirectory() async {
    final baseDir = await _directoryProvider();
    final exportsDir = Directory(p.join(baseDir.path, exportsFolderName));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    await _excludeEntityFromBackup(exportsDir);
    return exportsDir;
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

  Future<File?> pickImportJsonFile({
    String prefix = 'my_fitness_tale_import',
  }) async {
    final rawCleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final cleanPrefix = rawCleanPrefix.isEmpty
        ? 'my_fitness_tale_import'
        : rawCleanPrefix;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final fileName = '${cleanPrefix}_${timestamp}_$suffix.json';

    final importsDir = await getImportsDirectory();
    final stagedFile = File(p.join(importsDir.path, fileName));

    try {
      final bool picked;
      final handler = _fileImportHandler;
      if (handler != null) {
        picked = await handler(stagedFile);
      } else if (Platform.isAndroid || Platform.isIOS) {
        final result = await _fileImportChannel.invokeMethod<bool>(
          'pickImportFile',
          <String, String>{'destinationPath': stagedFile.path},
        );
        picked = result ?? false;
      } else {
        throw UnsupportedError(
          'Interactive file import picker is only supported on Android and iOS.',
        );
      }

      if (!picked) {
        if (await stagedFile.exists()) {
          await stagedFile.delete();
        }
        return null;
      }

      if (!await stagedFile.exists() || await stagedFile.length() == 0) {
        throw StateError('Selected import file is missing or empty.');
      }

      await _excludeEntityFromBackup(stagedFile);
      _logger.info(
        'Staged import JSON file $fileName (${await stagedFile.length()} bytes)',
      );
      return stagedFile;
    } catch (_) {
      if (await stagedFile.exists()) {
        try {
          await stagedFile.delete();
        } catch (deleteError, st) {
          _logger.warning(
            'Failed to clean up staged import file $fileName',
            deleteError,
            st,
          );
        }
      }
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

  Future<File> saveExportJson(
    String jsonContent, {
    String prefix = 'my_fitness_tale_export',
  }) async {
    final rawCleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final cleanPrefix = rawCleanPrefix.isEmpty
        ? 'my_fitness_tale_export'
        : rawCleanPrefix;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final fileName = '${cleanPrefix}_${timestamp}_$suffix.json';

    final exportsDir = await getExportsDirectory();
    final file = File(p.join(exportsDir.path, fileName));
    try {
      await file.writeAsString(jsonContent, flush: true);
      await _excludeEntityFromBackup(file);
    } catch (_) {
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (deleteError, st) {
          _logger.warning(
            'Failed to clean up partial export file $fileName',
            deleteError,
            st,
          );
        }
      }
      rethrow;
    }
    _logger.info(
      'Saved export JSON to $fileName (${jsonContent.length} chars)',
    );
    return file;
  }

  Future<File> saveExportSnapshot(
    Future<void> Function(String destinationPath) writeSnapshot, {
    String prefix = 'my_fitness_tale_snapshot',
  }) async {
    final rawCleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final cleanPrefix = rawCleanPrefix.isEmpty
        ? 'my_fitness_tale_snapshot'
        : rawCleanPrefix;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final fileName = '${cleanPrefix}_${timestamp}_$suffix.db';

    final exportsDir = await getExportsDirectory();
    final file = File(p.join(exportsDir.path, fileName));
    try {
      await writeSnapshot(file.path);
      if (!await file.exists() || await file.length() == 0) {
        throw StateError('Snapshot file was not created: $fileName');
      }
      await _excludeEntityFromBackup(file);
    } catch (_) {
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (deleteError, st) {
          _logger.warning(
            'Failed to clean up partial snapshot export file $fileName',
            deleteError,
            st,
          );
        }
      }
      rethrow;
    }
    final sizeBytes = await file.length();
    _logger.info(
      'Saved export database snapshot to $fileName ($sizeBytes bytes)',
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
    final cleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final cleanExt = extension.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final resolvedExt = cleanExt.isEmpty ? 'jpg' : cleanExt.toLowerCase();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 20).toRadixString(16).padLeft(5, '0');
    final fileName = '${cleanPrefix}_${timestamp}_$suffix.$resolvedExt';

    final picturesDir = await getPicturesDirectory();
    final file = File(p.join(picturesDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    _logger.info('Saved picture bytes to $fileName (${bytes.length} bytes)');
    return fileName;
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

  Future<bool> deletePicture(String uri) async {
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
      return false;
    } catch (e, st) {
      _logger.warning('Failed to delete local picture: $trimmed', e, st);
      return false;
    }
  }
}
