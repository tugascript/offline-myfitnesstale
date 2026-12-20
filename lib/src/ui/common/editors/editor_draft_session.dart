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
  String? Function()? _pending;

  bool get hasPending => _pending != null;

  EditorDraftCubit get _cubit =>
      _sharedCubit ?? (_ownedCubit ??= EditorDraftCubit());

  Future<String?> read() => _cubit.readScope(scope);

  Future<DraftReadResult> tryRead() => _cubit.tryReadScope(scope);

  void scheduleLazy(String? Function() buildPayload) {
    _timer?.cancel();
    _pending = buildPayload;
    _timer = Timer(
      const Duration(milliseconds: 350),
      () => flush(buildPayload()),
    );
  }

  Future<bool> flushPending() {
    final buildPayload = _pending;
    if (buildPayload == null) return Future.value(true);
    return flush(buildPayload());
  }

  void cancelPending() {
    _timer?.cancel();
    _pending = null;
  }

  Future<bool> flush(String? value) {
    _timer?.cancel();
    _pending = null;
    return _cubit.writeScope(scope, value);
  }

  Future<void> dispose() async {
    final buildPayload = _pending;
    final shouldFlush = buildPayload != null && (_timer?.isActive ?? false);
    _timer?.cancel();
    _pending = null;
    try {
      if (shouldFlush) {
        await _cubit.writeScope(scope, buildPayload());
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor_draft_session',
          context: ErrorDescription('while flushing draft for scope $scope'),
        ),
      );
    } finally {
      await _ownedCubit?.close();
    }
  }
}
