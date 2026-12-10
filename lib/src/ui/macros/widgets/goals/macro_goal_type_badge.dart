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
import '../../../core/design_system/design_system.dart';

class MacroGoalTypeBadge extends StatelessWidget {
  final MacroGoalType goalType;
  final bool isCompact;
  final FontWeight? fontWeight;

  const MacroGoalTypeBadge({
    super.key,
    required this.goalType,
    this.isCompact = false,
    this.fontWeight = FontWeight.bold,
  });

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(context);
    return AppBadge(
      label: _typeLabel(),
      icon: _typeIcon(),
      color: color,
      isCompact: isCompact,
      fontWeight: fontWeight,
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

  Color _typeColor(BuildContext context) {
    final isDark = context.appTheme.brightness == Brightness.dark;
    switch (goalType) {
      case MacroGoalType.flat:
        return context.appColors.info;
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
