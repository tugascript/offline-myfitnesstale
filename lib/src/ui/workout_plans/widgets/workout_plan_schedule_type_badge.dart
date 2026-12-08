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
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/base_badge.dart';

class WorkoutPlanScheduleTypeBadge extends StatelessWidget {
  final WorkoutPlanScheduleType? scheduleType;
  final DataDisplaySizesList sizes;
  final bool isCompact;

  const WorkoutPlanScheduleTypeBadge({
    super.key,
    required this.scheduleType,
    required this.sizes,
    this.isCompact = false,
  });

  Color _getScheduleTypeColor(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    switch (scheduleType) {
      case WorkoutPlanScheduleType.fixed:
        return colorScheme.primary;
      case WorkoutPlanScheduleType.moving:
        return colorScheme.secondary;
      case null:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseBadge(
      label: EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(
        scheduleType,
      ),
      color: _getScheduleTypeColor(context),
      sizes: sizes,
      isCompact: isCompact,
    );
  }
}
