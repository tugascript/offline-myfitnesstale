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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';

class ReminderWeekdayToggleRow extends StatelessWidget {
  final bool value;
  final String label;
  final DayOfWeek dayOfWeek;
  final String timeLabel;
  final TimeOfDay initialTime;
  final bool isLoading;
  final ValueChanged<bool> onChanged;
  final ValueChanged<DayOfWeek> onDayChanged;
  final ValueChanged<TimeOfDay> onTimeSelected;
  final Key switchKey;
  final Key dayKey;
  final Key timeKey;

  const ReminderWeekdayToggleRow({
    super.key,
    required this.switchKey,
    required this.dayKey,
    required this.timeKey,
    required this.value,
    required this.label,
    required this.dayOfWeek,
    required this.timeLabel,
    required this.initialTime,
    required this.isLoading,
    required this.onChanged,
    required this.onDayChanged,
    required this.onTimeSelected,
  });

  static String abbreviateDay(DayOfWeek day) {
    final name = day.name;
    return '${name[0].toUpperCase()}${name.substring(1, 3)}';
  }

  Widget _buildSwitch(AppSizes sizes) {
    return Semantics(
      label: label,
      toggled: value,
      enabled: !isLoading,
      onTap: !isLoading ? () => onChanged(!value) : null,
      excludeSemantics: true,
      child: AppSwitch(
        key: switchKey,
        value: value,
        enabled: !isLoading,
        onChanged: onChanged,
        thumbSize: sizes.subtitleFontSize,
        padding: EdgeInsets.all(sizes.halfSpacing),
      ),
    );
  }

  Widget _buildDayDropdown(AppSizes sizes) {
    return KeyedSubtree(
      key: dayKey,
      child: AppDropdown<DayOfWeek>(
        key: ValueKey(dayOfWeek),
        filled: true,
        value: dayOfWeek,
        emptyLabel: '',
        showEmptyValue: false,
        items: DayOfWeek.values,
        labelBuilder: ReminderWeekdayToggleRow.abbreviateDay,
        isLoading: isLoading,
        enabled: value,
        prefixIcon: Icon(Icons.calendar_today, size: sizes.bodyIconSize),
        onChanged: (day) {
          if (day != null) {
            onDayChanged(day);
          }
        },
      ),
    );
  }

  Widget _buildTimeField() {
    return AppTimePickerField(
      key: timeKey,
      displayValue: timeLabel,
      initialTime: initialTime,
      isLoading: isLoading,
      enabled: value,
      filled: true,
      onTimeSelected: value ? onTimeSelected : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final labelWidth = sizes.settingsLabelWidth;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final switchWidth = math.max(
      sizes.minTapTarget,
      sizes.subtitleFontSize * 2 + sizes.halfSpacing * 2,
    );
    final singleRowUsed = labelWidth + switchWidth + sizes.halfSpacing * 2;

    return LayoutBuilder(
      builder: (context, constraints) {
        final remainingForSelectors = constraints.maxWidth - singleRowUsed;
        final isTight =
            textScale > 1.2 || remainingForSelectors < 130.0 * textScale;

        final labelWidget = SizedBox(
          width: labelWidth,
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
        );

        if (isTight) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: labelWidget),
                  _buildSwitch(sizes),
                ],
              ),
              SizedBox(height: sizes.halfSpacing),
              Row(
                children: [
                  Expanded(child: _buildDayDropdown(sizes)),
                  SizedBox(width: sizes.halfSpacing),
                  Expanded(child: _buildTimeField()),
                ],
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            labelWidget,
            _buildSwitch(sizes),
            SizedBox(width: sizes.halfSpacing),
            Expanded(child: _buildDayDropdown(sizes)),
            SizedBox(width: sizes.halfSpacing),
            Expanded(child: _buildTimeField()),
          ],
        );
      },
    );
  }
}
