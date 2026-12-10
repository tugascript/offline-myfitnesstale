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

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../utils/tacker_scope.dart';

class MacroTrackerDateNavigator extends StatelessWidget {
  static const int historyWindowDays = 365;
  static final _dayFormat = DateFormat('EEE, MMM d, yyyy');
  static final _weekBoundFormat = DateFormat('MMM d');
  static final _monthFormat = DateFormat('MMMM yyyy');

  static DateTime defaultFirstDate(DateTime referenceDate) {
    final today = DateUtils.dateOnly(referenceDate);
    return DateTime(today.year, today.month, today.day - historyWindowDays);
  }

  final TrackerScope scope;
  final DateTime selectedDate;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onDatePicked;

  const MacroTrackerDateNavigator({
    super.key,
    required this.scope,
    required this.selectedDate,
    this.firstDate,
    this.lastDate,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onDatePicked,
  });

  String _formatHeaderDate() {
    switch (scope) {
      case TrackerScope.day:
        return _dayFormat.format(selectedDate);
      case TrackerScope.week:
        final start = DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day - (selectedDate.weekday - 1),
        );
        final end = DateTime(start.year, start.month, start.day + 6);
        return '${_weekBoundFormat.format(start)} - ${_weekBoundFormat.format(end)}';
      case TrackerScope.month:
        return _monthFormat.format(selectedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final today = DateUtils.dateOnly(DateTime.now());
    final effectiveLastDate = DateUtils.dateOnly(lastDate ?? today);
    final rawFirstDate = DateUtils.dateOnly(
      firstDate ?? defaultFirstDate(effectiveLastDate),
    );
    final effectiveFirstDate = rawFirstDate.isAfter(effectiveLastDate)
        ? effectiveLastDate
        : rawFirstDate;
    final selected = DateUtils.dateOnly(selectedDate);
    final DateTime initialDate;
    if (selected.isAfter(effectiveLastDate)) {
      initialDate = effectiveLastDate;
    } else if (selected.isBefore(effectiveFirstDate)) {
      initialDate = effectiveFirstDate;
    } else {
      initialDate = selected;
    }

    return Row(
      children: [
        AppIconButton(
          key: const ValueKey('macro-tracker-prev-btn'),
          icon: Icons.chevron_left,
          tooltip: 'Previous period',
          onPressed: canGoPrevious ? onPrevious : null,
        ),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: AppDatePickerField(
            key: const ValueKey('macro-tracker-date-btn'),
            labelText: 'Date',
            displayValue: _formatHeaderDate(),
            initialDate: initialDate,
            firstDate: effectiveFirstDate,
            lastDate: effectiveLastDate,
            onDateSelected: onDatePicked,
          ),
        ),
        SizedBox(width: sizes.quarterSpacing),
        AppIconButton(
          key: const ValueKey('macro-tracker-next-btn'),
          icon: Icons.chevron_right,
          tooltip: 'Next period',
          onPressed: canGoNext ? onNext : null,
        ),
      ],
    );
  }
}
