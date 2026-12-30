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

import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/utils/exercise_details.dart';
import '../../core/design_system/design_system.dart';
import 'cardio_svg_resolver.dart';
import 'entity_visual_thumbnail.dart';
import 'mini_muscles_thumbnail.dart';

/// Leading thumbnail for [ExerciseDto] list cards: shows the user's offline
/// photo when available, otherwise falls back to [MiniMusclesThumbnail]
/// (strength) or a blueprint cardio SVG (cardio).
class ExerciseVisualThumbnail extends StatelessWidget {
  final ExerciseDto exercise;

  const ExerciseVisualThumbnail({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    return switch (exercise.details) {
      StrengthExerciseDetails(:final muscles) => EntityVisualThumbnail(
        picture: exercise.picture,
        fallbackBuilder: (_) =>
            MiniMusclesThumbnail(muscles: muscles, framed: false),
      ),
      CardioExerciseDetails() => EntityVisualThumbnail.emblem(
        picture: exercise.picture,
        resolveAssetPath: () =>
            CardioSvgResolver.resolveAssetPath(exercise.name),
        accentColor: context.appColors.accentTeal,
      ),
    };
  }
}
