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

import 'package:equatable/equatable.dart';

import '../../../utils/nullable.dart';
import '../../utils/dates.dart';
import 'model.dart';

const String _table = 'editor_drafts';

enum EditorDraftColumns with Columns {
  id('id'),
  scope('scope'),
  payload('payload'),
  createdAt('created_at'),
  updatedAt('updated_at');

  @override
  final String value;
  const EditorDraftColumns(this.value);
}

/// Local recovery state. Never part of a published template or its history.
final class EditorDraft extends Equatable implements Model {
  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${EditorDraftColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${EditorDraftColumns.scope.value} TEXT NOT NULL UNIQUE,
    ${EditorDraftColumns.payload.value} TEXT NOT NULL,
    ${EditorDraftColumns.createdAt.value} INTEGER NOT NULL,
    ${EditorDraftColumns.updatedAt.value} INTEGER NOT NULL
  );
  ''';

  @override
  final int? id;
  final String scope;
  final String payload;

  @override
  final int createdAt;

  @override
  final int updatedAt;

  const EditorDraft({
    this.id,
    required this.scope,
    required this.payload,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EditorDraft.create(String scope, String payload) {
    final now = DateUtilities.getNowUtcUnix();
    return EditorDraft(
      scope: scope,
      payload: payload,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory EditorDraft.fromMap(Map<String, Object?> row) => EditorDraft(
    id: row[EditorDraftColumns.id.value] as int?,
    scope: row[EditorDraftColumns.scope.value] as String,
    payload: row[EditorDraftColumns.payload.value] as String,
    createdAt: row[EditorDraftColumns.createdAt.value] as int,
    updatedAt: row[EditorDraftColumns.updatedAt.value] as int,
  );

  factory EditorDraft.fromJson(Map<String, dynamic> json) =>
      EditorDraft.fromMap(json);

  @override
  EditorDraft copyWith({Nullable<int>? id, String? payload, int? updatedAt}) =>
      EditorDraft(
        id: id != null ? id.value : this.id,
        scope: scope,
        payload: payload ?? this.payload,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  Map<String, dynamic> toMap() => {
    EditorDraftColumns.id.value: id,
    EditorDraftColumns.scope.value: scope,
    EditorDraftColumns.payload.value: payload,
    EditorDraftColumns.createdAt.value: createdAt,
    EditorDraftColumns.updatedAt.value: updatedAt,
  };

  @override
  Map<String, dynamic> toJson() => toMap();

  @override
  List<Object?> get props => [id, scope, payload, createdAt, updatedAt];
}
