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

  static const List<({String table, String column})> _pictureTables = [
    (table: Equipment.table, column: 'picture'),
    (table: Exercise.table, column: 'picture'),
    (table: ExerciseRecord.table, column: 'picture'),
    (table: Workout.table, column: 'picture'),
    (table: WorkoutPlan.table, column: 'picture'),
  ];

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _storageService;

  PictureFileManager({
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? storageService,
  }) : _databaseHelper = databaseHelper ?? DatabaseHelper(),
       _storageService = storageService ?? LocalFileStorageService.create();

  static bool hasValidPicture(PictureData? picture) =>
      picture != null && picture.uri.trim().isNotEmpty;

  /// Canonicalizes a managed local picture URI to its relative basename when
  /// possible so bare filenames and managed absolute paths compare equal.
  Future<String?> normalizeLocalUri(String uri) async {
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
    try {
      final picturesDir = await _storageService.getPicturesDirectory();
      final root = p.normalize(p.absolute(picturesDir.path));
      final normalized = p.normalize(trimmed);
      if (!p.isWithin(root, normalized)) {
        return null;
      }
      return p.relative(normalized, from: root);
    } catch (e, st) {
      _logger.warning('Failed to normalize local picture URI: $trimmed', e, st);
      return null;
    }
  }

  Future<String> saveUploadedBytes(Uint8List bytes, {required String prefix}) =>
      _storageService.savePictureBytes(bytes, prefix: prefix);

  /// Counts references to a local picture URI across all 5 JSON-picture tables
  /// and `editor_drafts`.
  Future<int> countLocalPictureReferences(
    String uri, {
    DatabaseExecutor? db,
  }) async {
    final normalizedTarget = await normalizeLocalUri(uri);
    if (normalizedTarget == null) return 0;

    final executor = db ?? await _databaseHelper.db;
    var count = 0;

    for (final entry in _pictureTables) {
      final rows = await executor.query(
        entry.table,
        columns: [entry.column],
        where: '${entry.column} IS NOT NULL',
      );
      for (final row in rows) {
        final raw = row[entry.column];
        if (raw is! String || raw.trim().isEmpty) continue;
        try {
          final picture = PictureData.fromJson(raw);
          if (picture.storage != PictureStorage.files) continue;
          final normalized = await normalizeLocalUri(picture.uri);
          if (normalized == normalizedTarget) {
            count++;
          }
        } catch (e) {
          _logger.warning(
            'Ignoring corrupt picture JSON in ${entry.table}: $e',
          );
        }
      }
    }

    final draftRows = await executor.query(
      EditorDraft.table,
      columns: [EditorDraftColumns.payload.value],
      where: '${EditorDraftColumns.payload.value} LIKE ?',
      whereArgs: ['%$normalizedTarget%'],
    );
    for (final row in draftRows) {
      final payload = row[EditorDraftColumns.payload.value];
      if (payload is! String || payload.trim().isEmpty) continue;
      final uris = extractLocalPictureUrisFromJson(payload);
      for (final draftUri in uris) {
        final normalized = await normalizeLocalUri(draftUri);
        if (normalized == normalizedTarget) {
          count++;
        }
      }
    }

    return count;
  }

  /// Deletes [uri] from managed local storage only if zero DB rows and zero
  /// drafts reference it.
  Future<bool> deleteIfUnreferenced(String? uri, {DatabaseExecutor? db}) async {
    if (uri == null || uri.trim().isEmpty) return false;
    try {
      final refs = await countLocalPictureReferences(uri, db: db);
      if (refs > 0) return false;
      return await _storageService.deletePicture(uri);
    } catch (e, st) {
      _logger.warning(
        'Failed reference-checked deletion for picture URI: $uri',
        e,
        st,
      );
      return false;
    }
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
