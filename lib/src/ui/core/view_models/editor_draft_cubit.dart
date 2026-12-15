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
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/core/editor_draft_repository.dart';

final class EditorDraftCubit extends Cubit<String?> {
  EditorDraftCubit(this.scope) : super(null);
  final String scope;
  final _repository = EditorDraftRepository();
  Timer? _timer;
  Future<bool> _pending = Future.value(true);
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
    _timer = Timer(const Duration(milliseconds: 350), () => flush(value));
  }

  Future<bool> flush(String? value) {
    _timer?.cancel();
    return _pending = _pending.then((_) async {
      final result = await _repository.write(scope, value);
      if (!isClosed) emit(result.isErr() ? result.error.description : null);
      return result.isOk();
    });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }

  Future<List<Map<String, dynamic>>> unpublished(List<String> kinds) async {
    final drafts = <Map<String, dynamic>>[];
    for (final kind in kinds) {
      final keys = await _repository.unpublished(kind);
      if (keys.isErr()) continue;
      for (final key in keys.value) {
        final result = await _repository.read(key);
        if (result.isErr() || result.value == null) continue;
        try {
          final data = jsonDecode(result.value!) as Map<String, dynamic>;
          final details = data['items']['details'];
          if (details is Map<String, dynamic>) drafts.add(details);
        } catch (_) {
          continue;
        }
      }
    }
    return drafts;
  }
}
