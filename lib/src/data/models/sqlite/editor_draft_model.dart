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

import '../../utils/dates.dart';
import 'model.dart';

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
  static const table = 'editor_drafts';
  static const tableCreate = '''CREATE TABLE IF NOT EXISTS $table (
 id INTEGER PRIMARY KEY, scope TEXT NOT NULL UNIQUE, payload TEXT NOT NULL,
 created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)''';
  @override
  final int? id;
  final String scope, payload;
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
    id: row['id'] as int?,
    scope: row['scope'] as String,
    payload: row['payload'] as String,
    createdAt: row['created_at'] as int,
    updatedAt: row['updated_at'] as int,
  );
  @override
  EditorDraft copyWith({String? payload, int? updatedAt}) => EditorDraft(
    id: id,
    scope: scope,
    payload: payload ?? this.payload,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  @override
  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'scope': scope,
    'payload': payload,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
  @override
  Map<String, dynamic> toJson() => toMap();
  @override
  List<Object?> get props => [id, scope, payload, createdAt, updatedAt];
}
