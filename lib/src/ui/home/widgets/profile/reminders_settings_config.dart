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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/profile/dtos/reminders_config_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/time_of_day_value.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/profile_cubit.dart';
import 'reminder_toggle_row.dart';
import 'reminder_weekday_toggle_row.dart';

class RemindersSettingsConfig extends StatefulWidget {
  final RemindersConfigDto remindersConfig;
  final bool isLoading;
  final int profileId;

  const RemindersSettingsConfig({
    super.key,
    required this.remindersConfig,
    required this.isLoading,
    required this.profileId,
  });

  @override
  State<RemindersSettingsConfig> createState() =>
      _RemindersSettingsConfigState();
}

class _RemindersSettingsConfigState extends State<RemindersSettingsConfig> {
  bool _isUpdatingReminder = false;

  Future<void> _updateReminder(
    bool value,
    Future<void> Function(bool) update,
  ) async {
    if (widget.isLoading || _isUpdatingReminder) return;
    setState(() => _isUpdatingReminder = true);
    try {
      final cubit = context.read<ProfileCubit>();
      if (value) {
        final granted = await cubit.requestNotificationPermission();
        if (!mounted) return;
        if (!granted) {
          AppSnackBar.showError(
            context,
            cubit.state.error?.description ?? 'Please enable notifications in settings before enabling reminders.',
          );
          return;
        }
      }
      await update(value);
    } finally {
      if (mounted) setState(() => _isUpdatingReminder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remindersConfig = widget.remindersConfig;
    final sizes = context.appSizes;
    final isLoading = widget.isLoading || _isUpdatingReminder;
    final cubit = context.read<ProfileCubit>();

    return Column(
      key: const ValueKey('profile-reminders-settings'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Icon(Icons.notifications, size: sizes.subtitleIconSize),
            Text(
              " Reminders",
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        ReminderToggleRow(
          switchKey: const ValueKey('reminder-workouts'),
          timeKey: const ValueKey('reminder-workouts-time'),
          value: remindersConfig.workoutsOn,
          label: "Workouts",
          timeLabel: Formatters.formatTimeOfDay(
            remindersConfig.workoutsReminderTime,
          ),
          initialTime: TimeOfDay(
            hour: remindersConfig.workoutsReminderTime.hour,
            minute: remindersConfig.workoutsReminderTime.minute,
          ),
          isLoading: isLoading,
          onChanged: (value) => _updateReminder(
            value,
            (enabled) => cubit.updateRemindersConfig(workoutsOn: enabled),
          ),
          onTimeSelected: (picked) {
            cubit.updateRemindersConfig(
              workoutsReminderTime: TimeOfDayValue(
                hour: picked.hour,
                minute: picked.minute,
              ),
            );
          },
        ),
        SizedBox(height: sizes.spacing),
        ReminderToggleRow(
          switchKey: const ValueKey('reminder-macro-tracking'),
          timeKey: const ValueKey('reminder-macro-tracking-time'),
          value: remindersConfig.macroTrackingOn,
          label: "Macro Tracking",
          timeLabel: Formatters.formatTimeOfDay(
            remindersConfig.macroTrackingReminderTime,
          ),
          initialTime: TimeOfDay(
            hour: remindersConfig.macroTrackingReminderTime.hour,
            minute: remindersConfig.macroTrackingReminderTime.minute,
          ),
          isLoading: isLoading,
          onChanged: (value) => _updateReminder(
            value,
            (enabled) => cubit.updateRemindersConfig(macroTrackingOn: enabled),
          ),
          onTimeSelected: (picked) {
            cubit.updateRemindersConfig(
              macroTrackingReminderTime: TimeOfDayValue(
                hour: picked.hour,
                minute: picked.minute,
              ),
            );
          },
        ),
        SizedBox(height: sizes.spacing),
        ReminderWeekdayToggleRow(
          switchKey: const ValueKey('reminder-weight-records'),
          dayKey: const ValueKey('reminder-weight-records-day'),
          timeKey: const ValueKey('reminder-weight-records-time'),
          value: remindersConfig.weightRecordsOn,
          label: "Weight Records",
          dayOfWeek: remindersConfig.weightRecordsReminderTime.dayOfWeek,
          timeLabel: Formatters.formatTimeOfDay(
            remindersConfig.weightRecordsReminderTime.timeOfDay,
          ),
          initialTime: TimeOfDay(
            hour: remindersConfig.weightRecordsReminderTime.hour,
            minute: remindersConfig.weightRecordsReminderTime.minute,
          ),
          isLoading: isLoading,
          onChanged: (value) => _updateReminder(
            value,
            (enabled) => cubit.updateRemindersConfig(weightRecordsOn: enabled),
          ),
          onDayChanged: (DayOfWeek newDay) {
            cubit.updateRemindersConfig(
              weightRecordsReminderTime: remindersConfig
                  .weightRecordsReminderTime
                  .copyWith(dayOfWeek: newDay),
            );
          },
          onTimeSelected: (picked) {
            cubit.updateRemindersConfig(
              weightRecordsReminderTime: remindersConfig
                  .weightRecordsReminderTime
                  .copyWith(
                    timeOfDay: TimeOfDayValue(
                      hour: picked.hour,
                      minute: picked.minute,
                    ),
                  ),
            );
          },
        ),
      ],
    );
  }
}
