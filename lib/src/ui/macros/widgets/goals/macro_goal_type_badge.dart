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

import '../../../../data/utils/enums.dart';

class MacroGoalTypeBadge extends StatelessWidget {
  final MacroGoalType goalType;
  final double spacing;
  final double fontSize;
  final FontWeight fontWeight;

  const MacroGoalTypeBadge({
    super.key,
    required this.goalType,
    required this.spacing,
    required this.fontSize,
    this.fontWeight = FontWeight.bold,
  });

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(Theme.of(context).brightness);
    return Container(
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: spacing, vertical: spacing / 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        border: Border.all(color: color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_typeIcon(), size: fontSize * 1.2, color: color),
          SizedBox(width: spacing / 2),
          Flexible(
            child: Text(
              _typeLabel(),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _typeLabel() {
    switch (goalType) {
      case MacroGoalType.flat:
        return 'Flat Week';
      case MacroGoalType.calorieCycling:
        return 'Calorie Cycling';
    }
  }

  Color _typeColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (goalType) {
      case MacroGoalType.flat:
        return isDark ? Colors.blue.shade300 : Colors.blue.shade800;
      case MacroGoalType.calorieCycling:
        return isDark ? Colors.purple.shade300 : Colors.purple.shade700;
    }
  }

  IconData _typeIcon() {
    switch (goalType) {
      case MacroGoalType.flat:
        return Icons.calendar_view_week;
      case MacroGoalType.calorieCycling:
        return Icons.sync;
    }
  }
}
