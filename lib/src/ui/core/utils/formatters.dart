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

import 'package:flutter/services.dart';

import '../../../data/utils/enums.dart';
import '../../../data/utils/time_of_day_value.dart';
import 'converters.dart';

sealed class Formatters {
  static String _pad2(int value) => value < 10 ? '0$value' : '$value';
  static String _pad4(int value) => value.abs().toString().padLeft(4, '0');

  static String formatDate(Units unit, DateTime date) {
    final day = _pad2(date.day);
    final month = _pad2(date.month);
    final year = _pad4(date.year);
    switch (unit) {
      case Units.metric:
        return '$day/$month/$year';
      case Units.imperial:
        return '$month/$day/$year';
    }
  }

  static String formatRelativeDate(Units unit, DateTime date, {DateTime? now}) {
    final reference = (now ?? DateTime.now()).toLocal();
    final localDate = date.toLocal();
    final today = DateTime.utc(reference.year, reference.month, reference.day);
    final targetDay = DateTime.utc(
      localDate.year,
      localDate.month,
      localDate.day,
    );
    final days = today.difference(targetDay).inDays;

    if (days < 0 || days >= 30) {
      return formatDate(unit, localDate);
    }
    if (days == 0) {
      return 'Today';
    }
    if (days == 1) {
      return 'Yesterday';
    }
    if (days < 7) {
      return '$days days ago';
    }
    final weeks = days ~/ 7;
    if (weeks == 1) {
      return '1 week ago';
    }
    return '$weeks weeks ago';
  }

  static String formatDateTime(Units unit, DateTime time) {
    return '${formatDate(unit, time)} ${formatTime(time)}';
  }

  static String formatRelativeDateTime(
    Units unit,
    DateTime time, {
    DateTime? now,
  }) {
    final localTime = time.toLocal();
    return '${formatRelativeDate(unit, localTime, now: now)} ${formatTime(localTime)}';
  }

  static String formatTime(DateTime time) {
    return '${_pad2(time.hour)}:${_pad2(time.minute)}';
  }

  static String formatTimeOfDay(TimeOfDayValue time) {
    return time.toString();
  }

  static String formatDateTimeRange(
    Units unit,
    DateTime start,
    DateTime? end, {
    DateTime? now,
  }) {
    final startStr = formatRelativeDateTime(unit, start, now: now);
    if (end == null) {
      return startStr;
    }

    final localStart = start.toLocal();
    final localEnd = end.toLocal();
    final isSameDay =
        localStart.year == localEnd.year &&
        localStart.month == localEnd.month &&
        localStart.day == localEnd.day;

    if (isSameDay) {
      return '$startStr - ${formatTime(localEnd)}';
    }

    return '$startStr - ${formatRelativeDateTime(unit, localEnd, now: now)}';
  }

  static String formatDuration(int totalSecs) {
    final duration = Duration(seconds: totalSecs);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final remainingSeconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m ${remainingSeconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${remainingSeconds}s';
    } else {
      return '${remainingSeconds}s';
    }
  }

  static String formatTimer(int totalSecs) {
    final duration = Duration(seconds: totalSecs);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final remainingSeconds = duration.inSeconds.remainder(60);

    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  static String formatReps({
    required int minReps,
    required bool toMax,
    int? maxReps,
  }) {
    if (toMax) {
      return '$minReps-MAX';
    }

    if (maxReps != null && maxReps > minReps) {
      return '$minReps-$maxReps';
    }

    return '$minReps';
  }

  static final RegExp _weightDecimalPattern = RegExp(r'^\d*(?:\.\d{0,2})?$');

  static final TextInputFormatter weightDecimalInputFormatter =
      TextInputFormatter.withFunction(
        (oldValue, newValue) =>
            _weightDecimalPattern.hasMatch(newValue.text) ? newValue : oldValue,
      );

  static String formatWeight(double weight) {
    String formatted = weight.toStringAsFixed(2);
    if (formatted.endsWith('.00')) {
      return formatted.substring(0, formatted.length - 3);
    }
    if (formatted.endsWith('0')) {
      return formatted.substring(0, formatted.length - 1);
    }
    return formatted;
  }

  static String formatWeightGrams(
    Units unit,
    int grams, {
    bool includeUnit = true,
  }) {
    final value = unit == Units.imperial
        ? Converters.gramsToLbs(grams)
        : Converters.gramsToKg(grams);
    final formatted = value.toStringAsFixed(2);
    if (!includeUnit) {
      return formatted;
    }
    final unitLabel = unit == Units.imperial ? 'LBS' : 'KG';
    return '$formatted $unitLabel';
  }

  static String formatBodyFatPercent(int percentTimes100) {
    return '${Converters.intPercentToDouble(percentTimes100).toStringAsFixed(2)}%';
  }
}
