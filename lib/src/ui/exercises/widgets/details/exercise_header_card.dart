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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import './cardio_exercise_details_section.dart';

class ExerciseHeaderCard extends StatelessWidget {
  final ExerciseDto exerciseDto;
  final VoidCallback onFavoriteToggle;

  const ExerciseHeaderCard({
    super.key,
    required this.exerciseDto,
    required this.onFavoriteToggle,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final detailsSection = switch (exerciseDto.details) {
      StrengthExerciseDetails(:final muscleGroup, :final muscles) =>
        MusclesCarousel(
          muscleGroup: muscleGroup,
          muscles: muscles,
          equipments: exerciseDto.equipments ?? const [],
        ),
      final CardioExerciseDetails cardioDetails => CardioExerciseDetailsSection(
        details: cardioDetails,
        equipments: exerciseDto.equipments ?? const [],
      ),
    };

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CreatedByIcon(createdBy: exerciseDto.createdBy),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DifficultyBadge(difficulty: exerciseDto.difficulty),
                ),
              ),
              FavoriteIconButton(
                isFavorite: exerciseDto.isFavorite,
                onFavoriteToggle: onFavoriteToggle,
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          if (AppPicture.hasValidPicture(exerciseDto.picture)) ...[
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sizes.modalMaxWidth),
                child: AppPicture(picture: exerciseDto.picture!),
              ),
            ),
            SizedBox(height: sizes.spacing),
          ],
          detailsSection,
          if (exerciseDto.description.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            Text(
              'Description',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
            Text(
              exerciseDto.description,
              style: TextStyle(fontSize: sizes.fontSize),
            ),
          ],
        ],
      ),
    );
  }
}
