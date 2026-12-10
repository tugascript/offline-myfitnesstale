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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';

class SetTypeBadge extends StatelessWidget {
  final WorkoutSetType setType;
  final bool isCompact;

  const SetTypeBadge({super.key, required this.setType, this.isCompact = true});

  Color _getSetTypeColor(WorkoutSetType type) => switch (type) {
    WorkoutSetType.standard => Colors.blue,
    WorkoutSetType.drop => Colors.red,
    WorkoutSetType.superSet => Colors.purple,
    WorkoutSetType.giant => Colors.green,
    WorkoutSetType.pyramid => Colors.amber,
    WorkoutSetType.circuit => Colors.teal,
  };

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      label: EnumDisplayNames.getSetTypeDisplayName(setType),
      color: _getSetTypeColor(setType),
      textColor: context.appTheme.colorScheme.onSurface,
      isCompact: isCompact,
    );
  }
}
