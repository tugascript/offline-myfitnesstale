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
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/exercise_record_state.dart';
import './exercise_progress_record_card.dart';

final _skeletonExerciseRecord = ExerciseRecordDto(
  id: 0,
  exerciseId: 0,
  weight: 100000,
  reps: 8,
  maxStrength: 126667,
  recordDate: DateTime(2026, 1, 1),
  exercise: const ExerciseDto(
    id: 0,
    name: 'Loading Exercise Name...',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(primary: {}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  ),
);

void _noopTap(int _) {}

class ExerciseProgressRecordsList extends StatelessWidget {
  final Units units;
  final bool isLoading;
  final List<ExerciseRecordDto> exerciseRecords;
  final ExerciseRecordPagination pagination;
  final ScrollController? scrollController;
  final ValueChanged<int> onTapExercise;
  final String? loadMoreError;
  final VoidCallback? onRetryLoadMore;

  const ExerciseProgressRecordsList({
    super.key,
    required this.units,
    required this.isLoading,
    required this.exerciseRecords,
    required this.pagination,
    this.scrollController,
    required this.onTapExercise,
    this.loadMoreError,
    this.onRetryLoadMore,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    if (!isLoading && exerciseRecords.isEmpty) {
      return AppEmptyState.list(
        message: 'No exercise records found',
        illustration: const AppIllustration.compactEmptyState(
          assetPath: 'assets/svgs/empty_states/empty_history.svg',
        ),
      );
    }

    final isInitialLoading = isLoading && exerciseRecords.isEmpty;
    final hasMore = exerciseRecords.length < pagination.total;
    final showLoadingMore =
        isLoading && !isInitialLoading && exerciseRecords.isNotEmpty && hasMore;
    final showLoadMoreError =
        !isLoading &&
        exerciseRecords.isNotEmpty &&
        loadMoreError != null &&
        onRetryLoadMore != null;
    final showFooter = showLoadingMore || showLoadMoreError;

    return AppSkeleton(
      enabled: isInitialLoading,
      child: ListView.builder(
        controller: scrollController,
        itemCount: isInitialLoading
            ? 3
            : exerciseRecords.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (isInitialLoading) {
            return ExerciseProgressRecordCard(
              units: units,
              record: _skeletonExerciseRecord,
              onTapExercise: _noopTap,
            );
          }

          if (index == exerciseRecords.length) {
            if (showLoadMoreError) {
              return Padding(
                padding: EdgeInsets.all(sizes.padding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      loadMoreError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      key: const ValueKey(
                        'exercise-progress-history-load-more-retry',
                      ),
                      isLoading: false,
                      isDense: true,
                      label: 'Retry',
                      icon: Icons.refresh,
                      onPressed: onRetryLoadMore,
                    ),
                  ],
                ),
              );
            }
            return AppSkeleton(
              enabled: true,
              child: ExerciseProgressRecordCard(
                units: units,
                record: _skeletonExerciseRecord,
                onTapExercise: _noopTap,
              ),
            );
          }

          return ExerciseProgressRecordCard(
            units: units,
            record: exerciseRecords[index],
            onTapExercise: onTapExercise,
          );
        },
      ),
    );
  }
}
