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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

/// Shared Start/End date and time card used across all 4 workout record
/// editors (strength/cardio create & update).
class WorkoutRecordDurationCard extends StatelessWidget {
  static final DateFormat _metricTimeFormat = DateFormat('HH:mm');
  static final DateFormat _imperialTimeFormat = DateFormat('hh:mm a');

  final Units units;
  final DateTime startedAt;
  final DateTime completedAt;
  final bool isLoading;
  final ValueChanged<DateTime> onStartedAtChanged;
  final ValueChanged<DateTime> onCompletedAtChanged;

  const WorkoutRecordDurationCard({
    super.key,
    required this.units,
    required this.startedAt,
    required this.completedAt,
    required this.isLoading,
    required this.onStartedAtChanged,
    required this.onCompletedAtChanged,
  });

  static String formatTime(Units unit, DateTime dateTime) {
    switch (unit) {
      case Units.metric:
        return _metricTimeFormat.format(dateTime);
      case Units.imperial:
        return _imperialTimeFormat.format(dateTime);
    }
  }

  static (DateTime, DateTime) datePickerBounds(
    DateTime initialDate,
    DateTime now,
  ) {
    final defaultFirstDate = DateTime(now.year - 1);
    final initialDay = DateTime(
      initialDate.year,
      initialDate.month,
      initialDate.day,
    );
    final firstDate = initialDay.isBefore(defaultFirstDate)
        ? initialDay
        : defaultFirstDate;
    final lastDate = initialDate.isAfter(now) ? initialDate : now;
    return (firstDate, lastDate);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final now = DateTime.now();
    final (startFirstDate, startLastDate) = datePickerBounds(startedAt, now);
    final (endFirstDate, endLastDate) = datePickerBounds(completedAt, now);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Text(
            'Duration',
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppResponsiveFields(
            children: [
              AppDatePickerField(
                labelText: 'Start Date',
                displayValue: Formatters.formatDate(units, startedAt),
                initialDate: startedAt,
                firstDate: startFirstDate,
                lastDate: startLastDate,
                prefixIcon: Icons.calendar_today,
                filled: true,
                isLoading: isLoading,
                onDateSelected: (date) => onStartedAtChanged(
                  DateTime(
                    date.year,
                    date.month,
                    date.day,
                    startedAt.hour,
                    startedAt.minute,
                  ),
                ),
              ),
              AppTimePickerField(
                labelText: 'Start Time',
                displayValue: formatTime(units, startedAt),
                initialTime: TimeOfDay.fromDateTime(startedAt),
                prefixIcon: Icons.access_time,
                filled: true,
                isLoading: isLoading,
                onTimeSelected: (time) => onStartedAtChanged(
                  DateTime(
                    startedAt.year,
                    startedAt.month,
                    startedAt.day,
                    time.hour,
                    time.minute,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.inputSpacing),
          AppResponsiveFields(
            children: [
              AppDatePickerField(
                labelText: 'End Date',
                displayValue: Formatters.formatDate(units, completedAt),
                initialDate: completedAt,
                firstDate: endFirstDate,
                lastDate: endLastDate,
                prefixIcon: Icons.event_available,
                filled: true,
                isLoading: isLoading,
                onDateSelected: (date) => onCompletedAtChanged(
                  DateTime(
                    date.year,
                    date.month,
                    date.day,
                    completedAt.hour,
                    completedAt.minute,
                  ),
                ),
              ),
              AppTimePickerField(
                labelText: 'End Time',
                displayValue: formatTime(units, completedAt),
                initialTime: TimeOfDay.fromDateTime(completedAt),
                prefixIcon: Icons.access_time,
                filled: true,
                isLoading: isLoading,
                onTimeSelected: (time) => onCompletedAtChanged(
                  DateTime(
                    completedAt.year,
                    completedAt.month,
                    completedAt.day,
                    time.hour,
                    time.minute,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
