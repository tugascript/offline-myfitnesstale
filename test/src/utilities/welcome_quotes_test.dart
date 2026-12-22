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

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/ui/home/constants/welcome_quotes.dart';

void main() {
  test('kWelcomeQuotes contains at least 30 non-empty unique entries', () {
    expect(kWelcomeQuotes.length, greaterThanOrEqualTo(30));
    expect(kWelcomeQuotes.every((q) => q.trim().isNotEmpty), isTrue);
    expect(kWelcomeQuotes.toSet().length, kWelcomeQuotes.length);
  });

  test('pickWelcomeQuote is deterministic when seeded with Random', () {
    final first = pickWelcomeQuote(Random(42));
    final second = pickWelcomeQuote(Random(42));
    expect(first, equals(second));
    expect(kWelcomeQuotes, contains(first));
  });
}
