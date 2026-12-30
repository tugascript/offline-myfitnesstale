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

import 'dart:convert';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/editor_draft_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_plan_model.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/enums.dart';
import '../../utils/json_data.dart';

/// Repository-level coordinator for managed local picture files under
/// `<appDocs>/pictures/`.
///
/// Enforces reference counting across all 5 JSON-picture SQLite tables
/// (`equipment`, `exercises`, `exercise_records`, `workouts`, `workout_plans`)
/// plus `editor_drafts` so duplicating, replacing, deleting, or discarding a
/// draft never deletes a local file still referenced elsewhere.
final class PictureFileManager {
  static final Logger _logger = Logger('PictureFileManager');

  static const int _scanBatchSize = 250;

  static final List<({String table, String idColumn, String column})>
  _pictureTables = [
    (
      table: Equipment.table,
      idColumn: EquipmentColumns.id.value,
      column: EquipmentColumns.picture.value,
    ),
    (
      table: Exercise.table,
      idColumn: ExerciseColumns.id.value,
      column: ExerciseColumns.picture.value,
    ),
    (
      table: ExerciseRecord.table,
      idColumn: ExerciseRecordColumns.id.value,
      column: ExerciseRecordColumns.picture.value,
    ),
    (
      table: Workout.table,
      idColumn: WorkoutColumns.id.value,
      column: WorkoutColumns.picture.value,
    ),
    (
      table: WorkoutPlan.table,
      idColumn: WorkoutPlanColumns.id.value,
      column: WorkoutPlanColumns.picture.value,
    ),
  ];

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _storageService;

  PictureFileManager({
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? storageService,
  }) : _databaseHelper = databaseHelper ?? DatabaseHelper(),
       _storageService = storageService ?? LocalFileStorageService.create();

  String? _normalizeWithRoot(String uri, String? picturesRoot) {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) return null;
    if (!p.isAbsolute(trimmed)) {
      final normalized = p.normalize(trimmed);
      if (normalized.isEmpty ||
          normalized == '.' ||
          normalized == '..' ||
          p.split(normalized).contains('..')) {
        return null;
      }
      return normalized;
    }
    if (picturesRoot == null) return null;
    final normalized = p.normalize(trimmed);
    if (!p.isWithin(picturesRoot, normalized)) {
      return null;
    }
    return p.relative(normalized, from: picturesRoot);
  }

  Future<({String? root, bool failed})> _getPicturesRootResult() async {
    try {
      final picturesDir = await _storageService.getPicturesDirectory();
      return (root: p.normalize(p.absolute(picturesDir.path)), failed: false);
    } catch (e, st) {
      _logger.warning('Failed to resolve pictures directory root', e, st);
      return (root: null, failed: true);
    }
  }

  Future<String?> _getPicturesRoot() async =>
      (await _getPicturesRootResult()).root;

  /// Canonicalizes a managed local picture URI to its relative basename when
  /// possible so bare filenames and managed absolute paths compare equal.
  Future<String?> normalizeLocalUri(String uri) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) return null;
    if (!p.isAbsolute(trimmed)) {
      return _normalizeWithRoot(trimmed, null);
    }
    final root = await _getPicturesRoot();
    return _normalizeWithRoot(trimmed, root);
  }

  Future<String> saveUploadedBytes(Uint8List bytes, {required String prefix}) =>
      _storageService.savePictureBytes(bytes, prefix: prefix);

  /// Counts references to a local picture URI across all 5 JSON-picture tables
  /// and `editor_drafts`.
  Future<int> countLocalPictureReferences(String uri, {DatabaseExecutor? db}) =>
      _countReferences(uri, db: db);

  Future<int> _countReferences(
    String uri, {
    DatabaseExecutor? db,
    int? stopAt,
    String? preResolvedTarget,
    String? preResolvedRoot,
    bool rootPreResolved = false,
    bool failOnUnresolvedAbsoluteRef = false,
  }) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty && preResolvedTarget == null) return 0;

    String? picturesRoot = preResolvedRoot;
    var rootResolved = rootPreResolved;
    var rootFailed = false;
    Future<String?> resolveRoot() async {
      if (!rootResolved) {
        final result = await _getPicturesRootResult();
        picturesRoot = result.root;
        rootFailed = result.failed;
        rootResolved = true;
      }
      if (rootFailed && failOnUnresolvedAbsoluteRef) {
        throw StateError(
          'Pictures directory unavailable while verifying absolute references',
        );
      }
      return picturesRoot;
    }

    final normalizedTarget =
        preResolvedTarget ??
        (p.isAbsolute(trimmed)
            ? _normalizeWithRoot(trimmed, await resolveRoot())
            : _normalizeWithRoot(trimmed, null));
    if (normalizedTarget == null) return 0;

    Future<int> scan(DatabaseExecutor executor) => _scanReferences(
      executor,
      normalizedTarget: normalizedTarget,
      resolveRoot: resolveRoot,
      stopAt: stopAt,
    );

    if (db != null && db is! Database) {
      return scan(db);
    }
    final Database database = (db as Database?) ?? await _databaseHelper.db;
    if (_databaseHelper.isManagedDatabase(database)) {
      _databaseHelper.assertNotInActiveTransaction();
      return database.transaction(
        (txn) => _databaseHelper.runWithActiveTransactionZone(() => scan(txn)),
      );
    }
    return database.transaction(scan);
  }

  Future<int> _scanReferences(
    DatabaseExecutor executor, {
    required String normalizedTarget,
    required Future<String?> Function() resolveRoot,
    required int? stopAt,
  }) async {
    var count = 0;

    for (final entry in _pictureTables) {
      int? lastId;
      while (true) {
        final rows = await executor.query(
          entry.table,
          columns: [entry.idColumn, entry.column],
          where: lastId == null
              ? '${entry.column} IS NOT NULL'
              : '${entry.idColumn} > ? AND ${entry.column} IS NOT NULL',
          whereArgs: lastId == null ? null : [lastId],
          orderBy: '${entry.idColumn} ASC',
          limit: _scanBatchSize,
        );
        if (rows.isEmpty) break;
        for (final row in rows) {
          final raw = row[entry.column];
          if (raw is! String || raw.trim().isEmpty) continue;
          final PictureData picture;
          try {
            picture = PictureData.fromJson(raw);
          } catch (e) {
            _logger.warning(
              'Ignoring corrupt picture JSON in ${entry.table}: $e',
            );
            continue;
          }
          if (picture.storage != PictureStorage.files) continue;
          final root = p.isAbsolute(picture.uri.trim())
              ? await resolveRoot()
              : null;
          if (_normalizeWithRoot(picture.uri, root) == normalizedTarget) {
            count++;
            if (stopAt != null && count >= stopAt) {
              return count;
            }
          }
        }
        if (rows.length < _scanBatchSize) break;
        final nextLastId = rows.last[entry.idColumn];
        if (nextLastId is! int) break;
        lastId = nextLastId;
      }
    }

    int? lastDraftId;
    while (true) {
      final draftRows = await executor.query(
        EditorDraft.table,
        columns: [
          EditorDraftColumns.id.value,
          EditorDraftColumns.payload.value,
        ],
        where: lastDraftId == null
            ? null
            : '${EditorDraftColumns.id.value} > ?',
        whereArgs: lastDraftId == null ? null : [lastDraftId],
        orderBy: '${EditorDraftColumns.id.value} ASC',
        limit: _scanBatchSize,
      );
      if (draftRows.isEmpty) break;
      for (final row in draftRows) {
        final raw = row[EditorDraftColumns.payload.value];
        if (raw is! String || raw.trim().isEmpty) continue;
        final uris = extractLocalPictureUrisFromJson(raw);
        for (final draftUri in uris) {
          final root = p.isAbsolute(draftUri.trim())
              ? await resolveRoot()
              : null;
          if (_normalizeWithRoot(draftUri, root) == normalizedTarget) {
            count++;
            if (stopAt != null && count >= stopAt) {
              return count;
            }
          }
        }
      }
      if (draftRows.length < _scanBatchSize) break;
      final nextLastDraftId = draftRows.last[EditorDraftColumns.id.value];
      if (nextLastDraftId is! int) break;
      lastDraftId = nextLastDraftId;
    }

    return count;
  }

  /// Deletes [uri] from managed local storage only if zero DB rows and zero
  /// drafts reference it, preserving database/filesystem failures as errors.
  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  deleteIfUnreferencedResult(String? uri, {DatabaseExecutor? db}) async {
    if (uri == null || uri.trim().isEmpty) return ok(false);
    if (db == null ||
        (db is Database && _databaseHelper.isManagedDatabase(db))) {
      _databaseHelper.assertNotInActiveTransaction();
    }
    try {
      final trimmed = uri.trim();
      final isAbsolute = p.isAbsolute(trimmed);
      String? picturesRoot;
      if (isAbsolute) {
        final rootResult = await _getPicturesRootResult();
        if (rootResult.failed) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Failed to delete picture',
            ),
          );
        }
        picturesRoot = rootResult.root;
      }
      final normalized = _normalizeWithRoot(trimmed, picturesRoot);
      if (normalized == null) return ok(false);
      final refs = await _countReferences(
        trimmed,
        db: db,
        stopAt: 1,
        preResolvedTarget: normalized,
        preResolvedRoot: picturesRoot,
        rootPreResolved: isAbsolute,
        failOnUnresolvedAbsoluteRef: true,
      );
      if (refs > 0) return ok(false);
      final deleted = await _storageService.deletePicture(
        uri,
        rethrowErrors: true,
      );
      return ok(deleted);
    } catch (e, st) {
      _logger.warning(
        'Failed reference-checked deletion for picture URI: $uri',
        e,
        st,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to delete picture',
        ),
      );
    }
  }

  /// Deletes [uri] from managed local storage only if zero DB rows and zero
  /// drafts reference it.
  Future<bool> deleteIfUnreferenced(String? uri, {DatabaseExecutor? db}) async {
    final result = await deleteIfUnreferencedResult(uri, db: db);
    return result.isOk() ? result.value : false;
  }

  /// Cleans up [oldPicture] after a committed DB update/delete if it is a
  /// managed local file, is not equal to [newPicture], and has zero remaining
  /// references.
  Future<void> cleanupReplacedOrDeleted(
    PictureData? oldPicture, {
    PictureData? newPicture,
    DatabaseExecutor? db,
  }) async {
    if (oldPicture == null || oldPicture.storage != PictureStorage.files) {
      return;
    }
    final oldNorm = await normalizeLocalUri(oldPicture.uri);
    if (oldNorm == null) return;

    if (newPicture != null && newPicture.storage == PictureStorage.files) {
      final newNorm = await normalizeLocalUri(newPicture.uri);
      if (newNorm == oldNorm) return;
    }

    await deleteIfUnreferenced(oldPicture.uri, db: db);
  }

  /// Cleans up any managed local picture URIs found inside a consumed or
  /// deleted draft payload (skipping [alreadyCleanedPicture] when already
  /// checked).
  Future<void> cleanupDraftPayloadPictures(
    String? draftPayload, {
    PictureData? newPicture,
    PictureData? alreadyCleanedPicture,
    DatabaseExecutor? db,
  }) async {
    if (draftPayload == null || draftPayload.trim().isEmpty) return;
    final alreadyCleanedUri =
        alreadyCleanedPicture?.storage == PictureStorage.files
        ? alreadyCleanedPicture!.uri
        : null;
    for (final uri in extractLocalPictureUrisFromJson(draftPayload).toSet()) {
      if (uri == alreadyCleanedUri) continue;
      await cleanupReplacedOrDeleted(
        PictureData(storage: PictureStorage.files, uri: uri),
        newPicture: newPicture,
        db: db,
      );
    }
  }

  /// Extracts all local `PictureData` URIs found anywhere inside a JSON
  /// payload string (used for `editor_drafts` protection & discard cleanup).
  static List<String> extractLocalPictureUrisFromJson(String payload) {
    try {
      final decoded = jsonDecode(payload);
      final uris = <String>[];
      _collectPictureUris(decoded, uris);
      return uris;
    } catch (_) {
      return const [];
    }
  }

  static void _collectPictureUris(Object? node, List<String> out) {
    if (node is Map) {
      final storage = node['storage'];
      final uri = node['uri'];
      if (storage == PictureStorage.files.value &&
          uri is String &&
          uri.trim().isNotEmpty) {
        out.add(uri);
      }
      for (final value in node.values) {
        _collectPictureUris(value, out);
      }
    } else if (node is List) {
      for (final item in node) {
        _collectPictureUris(item, out);
      }
    }
  }
}
