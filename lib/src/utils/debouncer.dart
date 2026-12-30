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

/// Coalesces rapid calls (such as live search keystrokes) so [action] executes
/// once after [duration] of inactivity.
final class Debouncer {
  final Duration duration;
  Timer? _timer;
  bool _disposed = false;

  Debouncer({this.duration = const Duration(milliseconds: 250)});

  void run(void Function() action) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(duration, () {
      _timer = null;
      if (_disposed) return;
      action();
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    cancel();
  }
}
