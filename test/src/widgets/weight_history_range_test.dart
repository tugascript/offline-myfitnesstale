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
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';

void main() {
  test('HistoryDatePolicy builds 1W, 1M, 3M, 1Y, and All rolling presets', () {
    final now = DateTime(2026, 12, 24, 10, 0);
    final presets = HistoryDatePolicy.buildPresets(now: now);

    expect(presets.map((p) => p.label).toList(), [
      '1W',
      '1M',
      '3M',
      '1Y',
      'All',
    ]);
    expect(presets.last.range, isNull);
    expect(presets[0].range!.start, DateTime(2026, 12, 17));
    expect(presets[1].range!.start, DateTime(2026, 11, 24));
    expect(presets[2].range!.start, DateTime(2026, 9, 25));
    expect(presets[3].range!.start, DateTime(2025, 12, 24));
  });

  test(
    'matchingPresetLabel and formatRangeLabel handle All and custom ranges',
    () {
      final now = DateTime(2026, 12, 24, 10, 0);
      final presets = HistoryDatePolicy.buildPresets(now: now);

      expect(HistoryDatePolicy.matchingPresetLabel(null, presets), 'All');
      expect(
        HistoryDatePolicy.formatRangeLabel(Units.metric, null),
        'All time',
      );

      expect(
        HistoryDatePolicy.matchingPresetLabel(presets[2].range, presets),
        '3M',
      );

      final customMultiYear = DateTimeRange(
        start: DateTime(2020, 1, 1),
        end: DateTime(2026, 12, 24),
      );
      expect(
        HistoryDatePolicy.matchingPresetLabel(customMultiYear, presets),
        isNull,
      );
      expect(
        HistoryDatePolicy.formatRangeLabel(Units.metric, customMultiYear),
        isNot('All time'),
      );
    },
  );
}
