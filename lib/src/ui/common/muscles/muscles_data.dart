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

import '../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../core/design_system/design_system.dart';
import '../badges/muscle_group_badge.dart';
import 'muscles_wrap.dart';

class MusclesData extends StatelessWidget {
  final Set<MuscleGroup> muscleGroups;
  final Set<Muscle> primaryMuscles;
  final Set<Muscle> secondaryMuscles;
  final List<EquipmentDto> equipments;

  MuscleGroup? get muscleGroup =>
      muscleGroups.isNotEmpty ? muscleGroups.first : null;

  MusclesData({
    super.key,
    MuscleGroup? muscleGroup,
    Set<MuscleGroup>? muscleGroups,
    this.primaryMuscles = const <Muscle>{},
    this.secondaryMuscles = const <Muscle>{},
    this.equipments = const <EquipmentDto>[],
  }) : muscleGroups =
           muscleGroups ??
           (muscleGroup != null ? {muscleGroup} : const <MuscleGroup>{});

  MusclesData.fromTargetMuscles({
    super.key,
    MuscleGroup? muscleGroup,
    Set<MuscleGroup>? muscleGroups,
    required TargetMuscles muscles,
    this.equipments = const <EquipmentDto>[],
  }) : muscleGroups =
           muscleGroups ??
           (muscleGroup != null ? {muscleGroup} : const <MuscleGroup>{}),
       primaryMuscles = muscles.primary,
       secondaryMuscles = muscles.secondary;

  TargetMuscles get targetMuscles =>
      TargetMuscles(primary: primaryMuscles, secondary: secondaryMuscles);

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final hasPrimary = muscleGroups.isNotEmpty || primaryMuscles.isNotEmpty;
    final hasSecondary = secondaryMuscles.isNotEmpty || equipments.isNotEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: sizes.mediaMaxHeight),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasPrimary)
              _DataRow(
                left: muscleGroups.isNotEmpty
                    ? _MuscleGroupSection(muscleGroups: muscleGroups)
                    : null,
                right: primaryMuscles.isNotEmpty
                    ? MusclesWrap(
                        leading: Icon(Icons.bolt, size: sizes.subtitleFontSize),
                        title: 'Primary Muscles',
                        muscles: primaryMuscles,
                      )
                    : null,
              ),
            if (hasPrimary && hasSecondary) SizedBox(height: sizes.spacing),
            if (hasSecondary)
              _DataRow(
                left: equipments.isNotEmpty
                    ? _EquipmentData(equipments: equipments)
                    : null,
                right: secondaryMuscles.isNotEmpty
                    ? MusclesWrap(
                        leading: Icon(
                          Icons.adjust,
                          size: sizes.subtitleFontSize,
                        ),
                        title: 'Secondary Muscles',
                        muscles: secondaryMuscles,
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  final Widget? left;
  final Widget? right;

  const _DataRow({this.left, this.right});

  @override
  Widget build(BuildContext context) {
    if (left == null && right == null) return const SizedBox.shrink();
    if (left == null) return right!;
    if (right == null) return left!;

    final sizes = context.appSizes;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left!),
        SizedBox(width: sizes.spacing),
        Expanded(child: right!),
      ],
    );
  }
}

class _MuscleGroupSection extends StatelessWidget {
  final Set<MuscleGroup> muscleGroups;

  const _MuscleGroupSection({required this.muscleGroups});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    if (muscleGroups.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(Icons.workspaces_outline, size: sizes.subtitleFontSize),
            SizedBox(width: sizes.quarterSpacing),
            Flexible(
              child: Text(
                muscleGroups.length > 1 ? 'Muscle Groups' : 'Muscle Group',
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
          spacing: sizes.halfSpacing,
          runSpacing: sizes.halfSpacing,
          children: muscleGroups
              .map((mg) => MuscleGroupBadge(muscleGroup: mg))
              .toList(),
        ),
      ],
    );
  }
}

class _EquipmentData extends StatelessWidget {
  final List<EquipmentDto> equipments;

  const _EquipmentData({required this.equipments});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          spacing: sizes.halfSpacing,
          runSpacing: sizes.halfSpacing,
          children: equipments
              .map(
                (equipment) => AppChip(label: equipment.name, isCompact: true),
              )
              .toList(),
        ),
      ],
    );
  }
}
