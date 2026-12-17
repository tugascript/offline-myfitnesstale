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

import 'package:flutter/widgets.dart';

import '../../core/view_models/editor_draft_cubit.dart';

/// Per-scope debounced draft controller backed by [EditorDraftCubit].
final class EditorDraftSession {
  EditorDraftSession({required this.scope, required BuildContext context})
    : _sharedCubit = EditorDraftCubit.maybeOf(context);

  final String scope;
  final EditorDraftCubit? _sharedCubit;
  EditorDraftCubit? _ownedCubit;

  Timer? _timer;
  String? _scheduledValue;
  String? Function()? _scheduledBuilder;
  bool _hasScheduledWrite = false;

  EditorDraftCubit get _cubit =>
      _sharedCubit ?? (_ownedCubit ??= EditorDraftCubit());

  Future<String?> read() => _cubit.readScope(scope);

  void schedule(String? value) {
    _timer?.cancel();
    _scheduledValue = value;
    _scheduledBuilder = null;
    _hasScheduledWrite = true;
    _timer = Timer(const Duration(milliseconds: 350), () => flush(value));
  }

  void scheduleLazy(String? Function() buildPayload) {
    _timer?.cancel();
    _scheduledValue = null;
    _scheduledBuilder = buildPayload;
    _hasScheduledWrite = true;
    _timer = Timer(
      const Duration(milliseconds: 350),
      () => flush(buildPayload()),
    );
  }

  Future<bool> flushPending() {
    if (!_hasScheduledWrite) return Future.value(true);
    final value = _scheduledBuilder != null
        ? _scheduledBuilder!()
        : _scheduledValue;
    return flush(value);
  }

  Future<bool> flush(String? value) {
    _timer?.cancel();
    _hasScheduledWrite = false;
    _scheduledValue = null;
    _scheduledBuilder = null;
    return _cubit.writeScope(scope, value);
  }

  Future<void> dispose() async {
    if (_hasScheduledWrite && (_timer?.isActive ?? false)) {
      _timer?.cancel();
      _hasScheduledWrite = false;
      final pendingValue = _scheduledBuilder != null
          ? _scheduledBuilder!()
          : _scheduledValue;
      _scheduledValue = null;
      _scheduledBuilder = null;
      await _cubit.writeScope(scope, pendingValue);
    } else {
      _timer?.cancel();
      _scheduledBuilder = null;
    }
    await _ownedCubit?.close();
  }
}
