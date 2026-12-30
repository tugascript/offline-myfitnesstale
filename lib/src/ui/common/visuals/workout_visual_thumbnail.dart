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

import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../core/design_system/design_system.dart';
import 'cardio_svg_resolver.dart';
import 'entity_visual_thumbnail.dart';
import 'mini_muscles_thumbnail.dart';

/// Leading thumbnail for [WorkoutDto] cards and Home's workout banner.
class WorkoutVisualThumbnail extends StatelessWidget {
  final WorkoutDto workout;

  const WorkoutVisualThumbnail({super.key, required this.workout});

  @override
  Widget build(BuildContext context) {
    if (workout.isCardio) {
      return EntityVisualThumbnail.emblem(
        picture: workout.picture,
        resolveAssetPath: () =>
            CardioSvgResolver.resolveAssetPath(workout.name),
        accentColor: context.appColors.accentTeal,
      );
    }
    return EntityVisualThumbnail(
      picture: workout.picture,
      fallbackBuilder: (_) =>
          MiniMusclesThumbnail(muscles: workout.muscles, framed: false),
    );
  }
}
