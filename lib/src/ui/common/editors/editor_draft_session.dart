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
  EditorDraftSession({
    required this.scope,
    required BuildContext context,
    this._onStatusChanged,
  }) : _sharedCubit = EditorDraftCubit.maybeOf(context);

  final String scope;
  final EditorDraftCubit? _sharedCubit;
  final VoidCallback? _onStatusChanged;
  EditorDraftCubit? _ownedCubit;

  Timer? _timer;
  String? Function()? _pending;
  String? Function()? _retryBuilder;
  bool _hasUnsavedFailure = false;
  int _inFlightWriteCount = 0;
  int _writeEpoch = 0;

  bool get hasWriteFailure => _hasUnsavedFailure;
  bool get isWriting => _inFlightWriteCount > 0;
  bool get isPending => _pending != null || isWriting;
  bool get hasPending => _pending != null || _hasUnsavedFailure || isWriting;

  void _notifyIfChanged({required bool wasPending, required bool wasFailure}) {
    if (hasPending != wasPending || hasWriteFailure != wasFailure) {
      _onStatusChanged?.call();
    }
  }

  EditorDraftCubit get _cubit =>
      _sharedCubit ?? (_ownedCubit ??= EditorDraftCubit());

  Future<String?> read() => _cubit.readScope(scope);

  Future<DraftReadResult> tryRead() => _cubit.tryReadScope(scope);

  Future<void> awaitPendingWrites() => _cubit.awaitPendingWrites(scope);

  void notifyScopeCommitted() => _cubit.notifyScopeCommitted(scope);

  void scheduleLazy(String? Function() buildPayload) {
    final wasPending = hasPending;
    final wasFailure = hasWriteFailure;
    _timer?.cancel();
    _pending = buildPayload;
    _retryBuilder = buildPayload;
    _timer = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_flushWithBuilder(buildPayload)),
    );
    _notifyIfChanged(wasPending: wasPending, wasFailure: wasFailure);
  }

  Future<bool> flushPending() {
    final buildPayload = _pending ?? _retryBuilder;
    if (buildPayload == null) return Future.value(true);
    return _flushWithBuilder(buildPayload);
  }

  void cancelPending() {
    final wasPending = hasPending;
    final wasFailure = hasWriteFailure;
    _timer?.cancel();
    _pending = null;
    _retryBuilder = null;
    _hasUnsavedFailure = false;
    _notifyIfChanged(wasPending: wasPending, wasFailure: wasFailure);
  }

  Future<bool> flush(String? value, {bool retryOnFailure = true}) {
    final wasPending = hasPending;
    final wasFailure = hasWriteFailure;
    _timer?.cancel();
    _pending = null;
    if (!retryOnFailure) {
      _retryBuilder = null;
      _hasUnsavedFailure = false;
      _notifyIfChanged(wasPending: wasPending, wasFailure: wasFailure);
    }
    final epoch = ++_writeEpoch;
    return _writeAndTrack(
      epoch: epoch,
      payload: value,
      retryBuilder: () => value,
      retryOnFailure: retryOnFailure,
    );
  }

  Future<bool> _flushWithBuilder(String? Function() buildPayload) {
    _timer?.cancel();
    _pending = null;
    final epoch = ++_writeEpoch;
    final String? payload;
    try {
      payload = buildPayload();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor_draft_session',
          context: ErrorDescription('while building draft payload for $scope'),
        ),
      );
      if (epoch == _writeEpoch) {
        final wasPending = hasPending;
        final wasFailure = hasWriteFailure;
        _retryBuilder = buildPayload;
        _hasUnsavedFailure = true;
        _notifyIfChanged(wasPending: wasPending, wasFailure: wasFailure);
      }
      return Future.value(false);
    }
    return _writeAndTrack(
      epoch: epoch,
      payload: payload,
      retryBuilder: buildPayload,
      retryOnFailure: true,
    );
  }

  Future<bool> _writeAndTrack({
    required int epoch,
    required String? payload,
    required String? Function() retryBuilder,
    required bool retryOnFailure,
  }) async {
    final beforeStartPending = hasPending;
    final beforeStartFailure = hasWriteFailure;
    _inFlightWriteCount++;
    _notifyIfChanged(
      wasPending: beforeStartPending,
      wasFailure: beforeStartFailure,
    );
    var beforeUpdateFailure = hasWriteFailure;
    try {
      final ok = payload == null
          ? await _cubit.deleteScope(scope)
          : await _cubit.writeScope(scope, payload);
      beforeUpdateFailure = _hasUnsavedFailure;
      if (epoch == _writeEpoch) {
        if (ok) {
          _retryBuilder = null;
          _hasUnsavedFailure = false;
        } else if (retryOnFailure) {
          _retryBuilder = retryBuilder;
          _hasUnsavedFailure = true;
        }
      }
      return ok;
    } finally {
      final beforeEndPending = hasPending;
      _inFlightWriteCount--;
      _notifyIfChanged(
        wasPending: beforeEndPending,
        wasFailure: beforeUpdateFailure,
      );
    }
  }

  Future<void> dispose() async {
    final buildPayload = _pending ?? _retryBuilder;
    final shouldFlush =
        buildPayload != null &&
        ((_timer?.isActive ?? false) || _hasUnsavedFailure);
    _timer?.cancel();
    _pending = null;
    _retryBuilder = null;
    _hasUnsavedFailure = false;
    ++_writeEpoch;
    try {
      if (shouldFlush) {
        final payload = buildPayload();
        if (payload == null) {
          await _cubit.deleteScope(scope);
        } else {
          await _cubit.writeScope(scope, payload);
        }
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
