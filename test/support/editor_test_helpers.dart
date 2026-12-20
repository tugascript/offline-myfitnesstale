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

import 'package:flutter_test/flutter_test.dart';

/// Polls real-async futures (such as SQLite reads/writes) until [finder]
/// matches at least one widget, or [maxAttempts] is reached.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxAttempts = 20,
  Duration step = const Duration(milliseconds: 25),
  bool settle = true,
}) async {
  for (int i = 0; i < maxAttempts; i++) {
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump();
    if (finder.evaluate().isNotEmpty) break;
  }
  if (settle) {
    await tester.pumpAndSettle();
  }
}
