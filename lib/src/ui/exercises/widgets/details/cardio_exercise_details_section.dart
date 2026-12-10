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

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../core/design_system/design_system.dart';

class CardioExerciseDetailsSection extends StatelessWidget {
  final CardioExerciseDetails details;
  final List<EquipmentDto> equipments;

  const CardioExerciseDetailsSection({
    super.key,
    required this.details,
    this.equipments = const <EquipmentDto>[],
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final double chipSpacing = sizes.quarterSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(Icons.directions_run, size: sizes.subtitleFontSize),
            SizedBox(width: sizes.quarterSpacing),
            Flexible(
              child: Text(
                'Cardio Details',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        Wrap(
          spacing: chipSpacing,
          runSpacing: chipSpacing,
          children: [
            AppChip(
              label:
                  'Mode: ${EnumDisplayNames.getCardioBaseModeDisplayName(details.defaultMode)}',
              isCompact: true,
              backgroundColor: theme.colorScheme.secondary.withValues(
                alpha: 0.2,
              ),
            ),
            AppChip(
              label:
                  'Unit Type: ${EnumDisplayNames.getCardioUnitTypeDisplayName(details.unitType)}',
              isCompact: true,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
            ),
            AppChip(label: 'Unit: ${details.unit}', isCompact: true),
          ],
        ),
        if (equipments.isNotEmpty) ...[
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              Icon(Icons.fitness_center, size: sizes.subtitleFontSize),
              SizedBox(width: sizes.quarterSpacing),
              Flexible(
                child: Text(
                  'Equipment',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: chipSpacing,
            runSpacing: chipSpacing,
            children: equipments
                .map(
                  (equipment) =>
                      AppChip(label: equipment.name, isCompact: true),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}
