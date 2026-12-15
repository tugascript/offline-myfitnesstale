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

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../services/sqlite/editor_draft_dao.dart';

final class EditorDraftRepository {
  final _dao = EditorDraftDao();
  Future<Result<T, ServiceError<OperationErrorTypes>>> _run<T>(
    Future<T> Function() action,
  ) async {
    try {
      return ok(await action());
    } catch (_) {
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
    String? payload,
  ) => _run(() => _dao.write(scope, payload));
  Future<Result<List<String>, ServiceError<OperationErrorTypes>>> unpublished(
    String prefix,
  ) => _run(() => _dao.unpublished(prefix));
}
