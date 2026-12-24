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

import 'package:logging/logging.dart';

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../services/sqlite/editor_draft_dao.dart';
import 'repository.dart';

typedef UnpublishedDraftEntry = ({String scope, Map<String, dynamic> details});

final class EditorDraftRepository implements Repository {
  static final Logger _logger = Logger('EditorDraftRepository');

  EditorDraftRepository([EditorDraftDao? dao]) : _dao = dao ?? EditorDraftDao();

  final EditorDraftDao _dao;

  Future<Result<T, ServiceError<OperationErrorTypes>>> _run<T>(
    Future<T> Function() action,
  ) async {
    try {
      return ok(await action());
    } catch (error, stackTrace) {
      _logger.severe('Local draft operation failed', error, stackTrace);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Could not access local draft.',
        ),
      );
    }
  }

  Future<Result<String?, ServiceError<OperationErrorTypes>>> read(
    String scope,
  ) => _run(() => _dao.read(scope));

  Future<Result<void, ServiceError<OperationErrorTypes>>> write(
    String scope,
    String payload,
  ) => _run(() => _dao.write(scope, payload));

  Future<Result<void, ServiceError<OperationErrorTypes>>> delete(
    String scope,
  ) => _run(() => _dao.delete(scope));

  Future<Result<List<UnpublishedDraftEntry>, ServiceError<OperationErrorTypes>>>
  listUnpublishedDrafts(List<String> prefixes) => _run(() async {
    final rows = await _dao.readUnpublished(prefixes);
    final entries = <UnpublishedDraftEntry>[];
    for (final row in rows) {
      try {
        final data = jsonDecode(row.payload);
        if (data is! Map<String, dynamic>) continue;
        if (data['published'] == true) continue;
        final items = data['items'];
        if (items is! Map<String, dynamic>) continue;
        final details = items['details'];
        if (details is Map<String, dynamic>) {
          entries.add((scope: row.scope, details: details));
        }
      } catch (e, st) {
        _logger.warning(
          'Skipping corrupt unpublished draft for scope ${row.scope}',
          e,
          st,
        );
        continue;
      }
    }
    return entries;
  });
}
