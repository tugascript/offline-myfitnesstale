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

import '../../../core/design_system/design_system.dart';

class ReminderToggleRow extends StatelessWidget {
  final bool value;
  final String label;
  final String timeLabel;
  final TimeOfDay initialTime;
  final bool isLoading;
  final ValueChanged<bool> onChanged;
  final ValueChanged<TimeOfDay> onTimeSelected;
  final Key switchKey;
  final Key timeKey;

  const ReminderToggleRow({
    super.key,
    required this.switchKey,
    required this.timeKey,
    required this.value,
    required this.label,
    required this.timeLabel,
    required this.initialTime,
    required this.isLoading,
    required this.onChanged,
    required this.onTimeSelected,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        SizedBox(
          width: sizes.settingsLabelWidth,
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
        ),
        Semantics(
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
        ),
        SizedBox(width: sizes.halfSpacing),
        Expanded(
          child: AppTimePickerField(
            key: timeKey,
            displayValue: timeLabel,
            initialTime: initialTime,
            isLoading: isLoading,
            enabled: value,
            filled: true,
            onTimeSelected: value ? onTimeSelected : null,
          ),
        ),
      ],
    );
  }
}
