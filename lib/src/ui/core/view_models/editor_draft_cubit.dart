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

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/core/editor_draft_repository.dart';

final class EditorDraftCubit extends Cubit<String?> {
  EditorDraftCubit(this.scope, [EditorDraftRepository? repository])
    : _repository = repository ?? EditorDraftRepository(),
      super(null);

  final String scope;
  final EditorDraftRepository _repository;

  Timer? _timer;
  Future<bool> _pending = Future.value(true);
  String? _scheduledValue;
  bool _hasScheduledWrite = false;

  Future<String?> read() async {
    final result = await _repository.read(scope);
    if (result.isErr()) {
      if (!isClosed) emit(result.error.description);
      return null;
    }
    return result.value;
  }

  void schedule(String? value) {
    _timer?.cancel();
    _scheduledValue = value;
    _hasScheduledWrite = true;
    _timer = Timer(const Duration(milliseconds: 350), () => flush(value));
  }

  Future<bool> flushPending() {
    if (!_hasScheduledWrite) return Future.value(true);
    final value = _scheduledValue;
    return flush(value);
  }

  Future<bool> flush(String? value) {
    _timer?.cancel();
    _hasScheduledWrite = false;
    _scheduledValue = null;
    return _pending = _pending.then((_) async {
      final result = await _repository.write(scope, value);
      if (!isClosed) emit(result.isErr() ? result.error.description : null);
      return result.isOk();
    });
  }

  Future<bool> deleteScope(String targetScope) async {
    final result = await _repository.write(targetScope, null);
    return result.isOk();
  }

  Future<List<UnpublishedDraftEntry>> unpublishedEntries(
    List<String> kinds,
  ) async {
    final result = await _repository.listUnpublishedDrafts(kinds);
    if (result.isErr()) return const [];
    return result.value;
  }

  Future<List<Map<String, dynamic>>> unpublished(List<String> kinds) async {
    final entries = await unpublishedEntries(kinds);
    return [for (final entry in entries) entry.details];
  }

  @override
  Future<void> close() async {
    if (_hasScheduledWrite && (_timer?.isActive ?? false)) {
      _timer?.cancel();
      _hasScheduledWrite = false;
      final pendingValue = _scheduledValue;
      _scheduledValue = null;
      _pending = _pending.then((_) async {
        final result = await _repository.write(scope, pendingValue);
        return result.isOk();
      });
    } else {
      _timer?.cancel();
    }
    try {
      await _pending;
    } finally {
      await super.close();
    }
  }
}
