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

/// Shared date bounds and pagination/chart-cap constants for all record
/// histories and record creation forms.
abstract final class HistoryDatePolicy {
  static final DateTime earliestDate = DateTime(2000);
  static const int maxRangeDays = 365;
  static const int chartMaxRecords = 500;
  static const int detailPageSize = 50;
  static const int globalPageSize = 20;

  static bool isRangeDaySelectable(
    DateTime day,
    DateTime? selectedStartDay,
    DateTime? selectedEndDay,
  ) {
    final anchor = selectedStartDay ?? selectedEndDay;
    if (anchor == null) return true;
    return day.difference(anchor).inDays.abs() <= maxRangeDays;
  }

  static bool isWithinMaxRange(DateTimeRange range) =>
      range.end.difference(range.start).inDays <= maxRangeDays;

  static DateTimeRange clampInitialRange(DateTimeRange range, {DateTime? now}) {
    final effectiveNow = now ?? DateTime.now();
    final initialStart = range.start.isBefore(earliestDate)
        ? earliestDate
        : (range.start.isAfter(effectiveNow) ? effectiveNow : range.start);
    final initialEnd = range.end.isAfter(effectiveNow)
        ? effectiveNow
        : (range.end.isBefore(initialStart) ? initialStart : range.end);
    return DateTimeRange(start: initialStart, end: initialEnd);
  }

  static DateTimeRange clampRangeToMaxWindow(DateTimeRange range) {
    if (range.duration.inDays <= maxRangeDays) {
      return range;
    }
    return DateTimeRange(
      start: range.end.subtract(const Duration(days: maxRangeDays)),
      end: range.end,
    );
  }

  static DateTime formFirstDate(DateTime existingDate) =>
      existingDate.isBefore(earliestDate) ? existingDate : earliestDate;
}
