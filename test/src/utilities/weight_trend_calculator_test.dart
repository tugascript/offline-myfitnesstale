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
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/utils/weight_trend_calculator.dart';

WeightRecordDto _record(int id, DateTime date, int grams) =>
    WeightRecordDto(id: id, weight: grams, recordDate: date);

void main() {
  test('returns empty result for empty records', () {
    final result = WeightTrendCalculator.calculate(const []);
    expect(result.hasTrendLine, isFalse);
    expect(result.hasWeeklyRate, isFalse);
    expect(result.currentTrendGrams, isNull);
  });

  test('single record has no trendline or weekly rate', () {
    final result = WeightTrendCalculator.calculate([
      _record(1, DateTime(2026, 12, 1), 80000),
    ]);
    expect(result.trendPoints.length, 1);
    expect(result.hasTrendLine, isFalse);
    expect(result.hasWeeklyRate, isFalse);
  });

  test('averages multiple weigh-ins on the same calendar day and preserves latest timestamp', () {
    final morning = DateTime(2026, 12, 1, 7, 0);
    final evening = DateTime(2026, 12, 1, 20, 0);
    final nextDay = DateTime(2026, 12, 2, 7, 0);
    final result = WeightTrendCalculator.calculate([
      _record(3, nextDay, 80500),
      _record(2, evening, 81000),
      _record(1, morning, 80000),
    ]);
    expect(result.trendPoints.length, 2);
    expect(result.trendPoints.first.trendGrams, 80500);
    expect(result.trendPoints.first.date, evening);
    expect(result.hasTrendLine, isTrue);
    expect(result.hasWeeklyRate, isFalse);
  });

  test('rejects invalid alpha values', () {
    expect(
      () => WeightTrendCalculator.calculate([
        _record(1, DateTime(2026, 12, 1), 80000),
      ], alpha: double.nan),
      throwsArgumentError,
    );
    expect(
      () => WeightTrendCalculator.calculate([
        _record(1, DateTime(2026, 12, 1), 80000),
      ], alpha: 0),
      throwsArgumentError,
    );
    expect(
      () => WeightTrendCalculator.calculate([
        _record(1, DateTime(2026, 12, 1), 80000),
      ], alpha: 1.5),
      throwsArgumentError,
    );
  });

  test(
    'exact 7-day boundary computes weekly rate while 6-day span does not',
    () {
      final sixDays = WeightTrendCalculator.calculate([
        _record(1, DateTime(2026, 3, 2, 8, 0), 80000),
        _record(2, DateTime(2026, 3, 8, 8, 0), 79000),
      ]);
      expect(sixDays.hasWeeklyRate, isFalse);

      final sevenDays = WeightTrendCalculator.calculate([
        _record(1, DateTime(2026, 3, 2, 8, 0), 80000),
        _record(2, DateTime(2026, 3, 9, 8, 0), 79000),
      ]);
      expect(sevenDays.hasWeeklyRate, isTrue);
      expect(sevenDays.weeklyRateGrams!, lessThan(0));
    },
  );

  test('computes negative weekly rate over 14-day steady cut', () {
    final records = [
      for (var day = 0; day <= 14; day++)
        _record(day + 1, DateTime(2026, 12, 1 + day), 80000 - day * 100),
    ];
    final result = WeightTrendCalculator.calculate(records);
    expect(result.hasTrendLine, isTrue);
    expect(result.hasWeeklyRate, isTrue);
    expect(result.currentTrendGrams!, lessThan(80000));
    expect(result.weeklyRateGrams!, lessThan(0));
  });
}
