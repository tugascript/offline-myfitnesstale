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

import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';

class InMemoryEditorDraftDao implements EditorDraftDao {
  final Map<String, String> _store = {};

  @override
  DatabaseHelper get databaseHelper => DatabaseHelper();

  @override
  Future<String?> read(String scope, [Transaction? trx]) async => _store[scope];

  @override
  Future<List<({String scope, String payload})>> readUnpublished(
    List<String> prefixes, [
    Transaction? trx,
  ]) async {
    final result = <({String scope, String payload})>[];
    for (final entry in _store.entries) {
      if (prefixes.any((prefix) => entry.key.startsWith('$prefix:new:'))) {
        result.add((scope: entry.key, payload: entry.value));
      }
    }
    return result;
  }

  @override
  Future<void> delete(String scope, [Transaction? trx]) async {
    _store.remove(scope);
  }

  @override
  Future<String?> deleteReturningPayload(
    String scope, [
    Transaction? trx,
  ]) async => _store.remove(scope);

  @override
  Future<void> write(String scope, String payload, [Transaction? trx]) async {
    _store[scope] = payload;
  }
}

EditorDraftCubit createInMemoryEditorDraftCubit([
  InMemoryEditorDraftDao? dao,
]) => EditorDraftCubit(EditorDraftRepository(dao ?? InMemoryEditorDraftDao()));
