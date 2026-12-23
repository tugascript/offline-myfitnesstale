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
import '../../core/utils/formatters.dart';

/// Rolling date-range presets displayed on history filter bars.
enum HistoryDatePreset {
  oneWeek('1W', 7),
  oneMonth('1M', 30),
  threeMonths('3M', 90),
  oneYear('1Y', 365),
  all('All', null);

  final String label;
  final int? days;

  const HistoryDatePreset(this.label, this.days);
}

/// Shared date bounds, quick presets, and pagination constants for all record
/// histories and record creation forms.
abstract final class HistoryDatePolicy {
  static final DateTime earliestDate = DateTime(2000);
  static const int defaultRangeDays = 90;
  static const int detailPageSize = 50;
  static const int globalPageSize = 20;

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns `true` when [a] and [b] represent the same calendar-day range
  /// (or are both `null` for "All time").
  static bool isSameCalendarRange(DateTimeRange? a, DateTimeRange? b) {
    if (a == null || b == null) return a == b;
    return _isSameDay(a.start, b.start) && _isSameDay(a.end, b.end);
  }

  /// Resolves an initial [DateTimeRange] from a cached `(start, end)` tuple,
  /// defaulting to the last [defaultRangeDays] days anchored at [now].
  /// When [preserveNull] is `true`, a `null` [cached] tuple represents an
  /// explicit "All time" selection and is returned as `null`.
  static DateTimeRange? initialRange(
    (DateTime, DateTime)? cached, {
    DateTime? now,
    bool preserveNull = false,
  }) {
    if (cached != null) {
      return DateTimeRange(start: cached.$1, end: cached.$2);
    }
    if (preserveNull) {
      return null;
    }
    final effectiveNow = now ?? DateTime.now();
    return DateTimeRange(
      start: DateTime(
        effectiveNow.year,
        effectiveNow.month,
        effectiveNow.day - defaultRangeDays,
      ),
      end: effectiveNow,
    );
  }

  /// Converts a nullable [DateTimeRange] to a `(start, end)` record tuple.
  static (DateTime, DateTime)? toRecord(DateTimeRange? range) =>
      range != null ? (range.start, range.end) : null;

  /// Builds rolling presets (`1W · 1M · 3M · 1Y · All`) anchored at [now].
  static List<AppDateRangePreset> buildPresets({DateTime? now}) {
    final effectiveNow = now ?? DateTime.now();
    final today = DateTime(
      effectiveNow.year,
      effectiveNow.month,
      effectiveNow.day,
    );
    return [
      for (final preset in HistoryDatePreset.values)
        AppDateRangePreset(
          label: preset.label,
          range: preset.days == null
              ? null
              : DateTimeRange(
                  start: DateTime(
                    today.year,
                    today.month,
                    today.day - preset.days!,
                  ),
                  end: effectiveNow,
                ),
        ),
    ];
  }

  /// Returns the matching preset label for [selectedRange], or `null` when a
  /// custom range is active.
  static String? matchingPresetLabel(
    DateTimeRange? selectedRange,
    List<AppDateRangePreset> presets,
  ) {
    if (selectedRange == null) {
      return HistoryDatePreset.all.label;
    }
    for (final preset in presets) {
      final range = preset.range;
      if (range != null &&
          _isSameDay(selectedRange.start, range.start) &&
          _isSameDay(selectedRange.end, range.end)) {
        return preset.label;
      }
    }
    return null;
  }

  /// Formats [range] for the filter bar button, returning `'All time'` when
  /// [range] is `null`.
  static String formatRangeLabel(Units units, DateTimeRange? range) {
    if (range == null) return 'All time';
    return '${Formatters.formatDate(units, range.start)} - '
        '${Formatters.formatDate(units, range.end)}';
  }

  /// Clamps [range] into `[earliestDate, now]` for use as `showDateRangePicker`
  /// `initialDateRange`. When [range] is `null`, defaults to the last 90 days.
  static DateTimeRange clampInitialRange(
    DateTimeRange? range, {
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    final effectiveRange =
        range ??
        DateTimeRange(
          start: DateTime(
            effectiveNow.year,
            effectiveNow.month,
            effectiveNow.day - defaultRangeDays,
          ),
          end: effectiveNow,
        );
    final initialStart = effectiveRange.start.isBefore(earliestDate)
        ? earliestDate
        : (effectiveRange.start.isAfter(effectiveNow)
              ? effectiveNow
              : effectiveRange.start);
    final initialEnd = effectiveRange.end.isAfter(effectiveNow)
        ? effectiveNow
        : (effectiveRange.end.isBefore(initialStart)
              ? initialStart
              : effectiveRange.end);
    return DateTimeRange(start: initialStart, end: initialEnd);
  }

  static DateTime formFirstDate(DateTime existingDate) =>
      existingDate.isBefore(earliestDate) ? existingDate : earliestDate;
}
