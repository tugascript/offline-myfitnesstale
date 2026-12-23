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

import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import 'history_date_policy.dart';

/// Shared wrapper around [AppDateRangeFilterBar] wired to [HistoryDatePolicy]
/// presets, bounds, formatting, and calendar-day no-op deduplication.
class HistoryDateRangeFilterBar extends StatelessWidget {
  final Units units;
  final DateTimeRange? selectedRange;
  final ValueChanged<DateTimeRange?> onChanged;

  const HistoryDateRangeFilterBar({
    super.key,
    required this.units,
    required this.selectedRange,
    required this.onChanged,
  });

  void _emitIfChanged(DateTimeRange? next) {
    if (HistoryDatePolicy.isSameCalendarRange(next, selectedRange)) return;
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final presets = HistoryDatePolicy.buildPresets(now: now);
    final activePresetLabel = HistoryDatePolicy.matchingPresetLabel(
      selectedRange,
      presets,
    );
    final pickerInitialRange = HistoryDatePolicy.clampInitialRange(
      selectedRange,
      now: now,
    );
    final dateRangeText = HistoryDatePolicy.formatRangeLabel(
      units,
      selectedRange,
    );

    return AppDateRangeFilterBar(
      selectedRange: pickerInitialRange,
      formattedRange: dateRangeText,
      firstDate: HistoryDatePolicy.earliestDate,
      lastDate: now,
      presets: presets,
      activePresetLabel: activePresetLabel,
      onPresetSelected: (preset) {
        final freshPresets = HistoryDatePolicy.buildPresets(
          now: DateTime.now(),
        );
        final fresh = freshPresets.firstWhere(
          (p) => p.label == preset.label,
          orElse: () => preset,
        );
        _emitIfChanged(fresh.range);
      },
      onRangeSelected: _emitIfChanged,
    );
  }
}
