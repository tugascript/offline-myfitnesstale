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

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// Manages elapsed time, pause/resume, and 1-second tick notifications for
/// active cardio exercises without rebuilding the entire widget tree each tick.
final class ActiveCardioClockController {
  DateTime Function()? _nowProvider;
  Duration _accumulatedElapsed = Duration.zero;
  DateTime? _runningSince;
  Timer? _timer;
  bool _disposed = false;

  final ValueNotifier<int> elapsedSeconds = ValueNotifier<int>(0);

  ActiveCardioClockController({DateTime Function()? now}) : _nowProvider = now;

  DateTime _now() => (_nowProvider ?? clock.now)();

  bool get isPaused => _runningSince == null;

  int get accumulatedMs => _accumulatedElapsed.inMilliseconds;

  int? get runningSinceMs => _runningSince?.millisecondsSinceEpoch;

  Duration get currentElapsed {
    final runningSince = _runningSince;
    if (runningSince == null) return _accumulatedElapsed;
    final delta = _now().difference(runningSince);
    if (delta.isNegative) return _accumulatedElapsed;
    return _accumulatedElapsed + delta;
  }

  int get currentElapsedSeconds => currentElapsed.inSeconds;

  void reset({
    DateTime Function()? now,
    required Duration initialAccumulatedElapsed,
    required DateTime? initialRunningSince,
    required bool initialPaused,
  }) {
    _nowProvider = now;
    _accumulatedElapsed = initialAccumulatedElapsed;
    _runningSince = initialPaused ? null : (initialRunningSince ?? _now());
    elapsedSeconds.value = currentElapsedSeconds;
    _startTimer();
  }

  void togglePause() {
    final runningSince = _runningSince;
    if (runningSince != null) {
      final delta = _now().difference(runningSince);
      if (!delta.isNegative) {
        _accumulatedElapsed += delta;
      }
      _runningSince = null;
    } else {
      _runningSince = _now();
    }
    elapsedSeconds.value = currentElapsedSeconds;
  }

  void handleAppResumed() {
    if (!_disposed && !isPaused) {
      elapsedSeconds.value = currentElapsedSeconds;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || isPaused) return;
      elapsedSeconds.value = currentElapsedSeconds;
    });
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    elapsedSeconds.dispose();
  }

  static String formatElapsed(int seconds) {
    if (seconds >= 3600) {
      final hours = seconds ~/ 3600;
      final minutes = (seconds % 3600) ~/ 60;
      final remainingSeconds = seconds % 60;
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${remainingSeconds.toString().padLeft(2, '0')}';
    }
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }
}
