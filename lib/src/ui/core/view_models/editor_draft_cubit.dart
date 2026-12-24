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

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/core/editor_draft_repository.dart';
import '../../../utils/errors.dart';
import '../../../utils/result.dart';

typedef DraftReadResult = ({String? payload, bool ok});

final class EditorDraftCubit extends Cubit<String?> {
  static final Logger _logger = Logger('EditorDraftCubit');

  EditorDraftCubit([EditorDraftRepository? repository])
    : _repository = repository ?? EditorDraftRepository(),
      super(null);

  final EditorDraftRepository _repository;
  final Map<String, Future<bool>> _pendingByScope = {};
  final ValueNotifier<({int seq, String? kind})> _revision = ValueNotifier((
    seq: 0,
    kind: null,
  ));

  ValueListenable<({int seq, String? kind})> get revision => _revision;

  static String? _unpublishedKindForScope(String scope) {
    final sep = scope.indexOf(':new:');
    return sep > 0 ? scope.substring(0, sep) : null;
  }

  static EditorDraftCubit? maybeOf(BuildContext context) {
    try {
      return context.read<EditorDraftCubit>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static Future<T> withContext<T>(
    BuildContext context,
    Future<T> Function(EditorDraftCubit cubit) action,
  ) async {
    final shared = maybeOf(context);
    if (shared != null) return action(shared);
    final fallback = EditorDraftCubit();
    try {
      return await action(fallback);
    } finally {
      await fallback.close();
    }
  }

  Future<void> awaitPendingWrites(String scope) async {
    for (
      var pending = _pendingByScope[scope];
      pending != null;
      pending = _pendingByScope[scope]
    ) {
      await pending;
    }
  }

  Future<DraftReadResult> tryReadScope(String scope) async {
    await awaitPendingWrites(scope);
    final result = await _repository.read(scope);
    if (result.isErr()) {
      if (!isClosed) emit(result.error.description);
      return (payload: null, ok: false);
    }
    if (!isClosed && state != null) emit(null);
    return (payload: result.value, ok: true);
  }

  Future<String?> readScope(String scope) async =>
      (await tryReadScope(scope)).payload;

  Future<bool> _enqueueScopeMutation(
    String scope,
    Future<Result<void, ServiceError<OperationErrorTypes>>> Function() action, {
    required bool markUnpublishedRevision,
  }) {
    final previous = _pendingByScope[scope] ?? Future<bool>.value(true);
    final unpublishedKind = markUnpublishedRevision
        ? _unpublishedKindForScope(scope)
        : null;
    late final Future<bool> next;
    next = previous.then((_) async {
      var wroteUnpublished = false;
      try {
        final result = await action();
        if (!isClosed) {
          emit(result.isErr() ? result.error.description : null);
          wroteUnpublished = result.isOk() && unpublishedKind != null;
        }
        return result.isOk();
      } catch (error, stackTrace) {
        _logger.severe(
          'Unexpected draft mutation failure for $scope',
          error,
          stackTrace,
        );
        if (!isClosed) emit('Could not access local draft.');
        return false;
      } finally {
        if (identical(_pendingByScope[scope], next)) {
          _pendingByScope.remove(scope);
        }
        if (wroteUnpublished && !isClosed) {
          _revision.value = (
            seq: _revision.value.seq + 1,
            kind: unpublishedKind,
          );
        }
      }
    });
    _pendingByScope[scope] = next;
    return next;
  }

  Future<bool> writeScope(String scope, String value) => _enqueueScopeMutation(
    scope,
    () => _repository.write(scope, value),
    markUnpublishedRevision: true,
  );

  Future<bool> deleteScope(String targetScope) => _enqueueScopeMutation(
    targetScope,
    () => _repository.delete(targetScope),
    markUnpublishedRevision: true,
  );

  void notifyScopeCommitted(String scope) {
    if (isClosed) return;
    if (state != null) emit(null);
    final unpublishedKind = _unpublishedKindForScope(scope);
    if (unpublishedKind != null) {
      _revision.value = (seq: _revision.value.seq + 1, kind: unpublishedKind);
    }
  }

  Future<List<UnpublishedDraftEntry>> unpublishedEntries(
    List<String> kinds,
  ) async {
    while (_pendingByScope.isNotEmpty) {
      await Future.wait(_pendingByScope.values.toList());
    }
    final result = await _repository.listUnpublishedDrafts(kinds);
    if (result.isErr()) return const [];
    return result.value;
  }

  @override
  Future<void> close() async {
    try {
      while (_pendingByScope.isNotEmpty) {
        await Future.wait(_pendingByScope.values.toList());
      }
    } finally {
      await super.close();
      _revision.dispose();
    }
  }
}
