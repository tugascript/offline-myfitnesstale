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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../../data/utils/json_data.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/exercise_cubit.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/cardio_goal/create_cardio_goal_modal.dart';
import '../widgets/details/exercise_header_card.dart';
import '../widgets/details/exercise_skeleton_placeholder.dart';
import '../widgets/strength_goal/create_strength_goal_modal.dart';
import 'exercise_edit_screen.dart';

const _skeletonStrengthExercise = ExerciseDto(
  id: 0,
  name: 'Loading Exercise Name',
  description: 'Loading exercise description placeholder...',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.push,
    muscles: TargetMuscles(primary: {}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  difficulty: Difficulty.beginner,
  createdBy: CreatedBy.system,
);

const _skeletonCardioExercise = ExerciseDto(
  id: 0,
  name: 'Loading Cardio Exercise',
  description: 'Loading exercise description placeholder...',
  details: CardioExerciseDetails(
    defaultMode: CardioBaseMode.time,
    unitType: CardioUnitType.distance,
    unit: 'km',
  ),
  difficulty: Difficulty.beginner,
  createdBy: CreatedBy.system,
);

class ExerciseDetailScreen extends StatefulWidget {
  static const name = "exercise-detail";

  final int exerciseId;
  final ExerciseType? exerciseType;

  const ExerciseDetailScreen({
    super.key,
    required this.exerciseId,
    this.exerciseType,
  });

  static String location(int exerciseId, {ExerciseType? type}) {
    final base = Routes.exerciseDetail.name.replaceFirst(
      ':id',
      exerciseId.toString(),
    );
    if (type == null) {
      return base;
    }
    return '$base?type=${type.value}';
  }

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    context.read<ExerciseCubit>().getExercise(widget.exerciseId);
  }

  @override
  void didUpdateWidget(covariant ExerciseDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exerciseId != widget.exerciseId) {
      context.read<ExerciseCubit>().getExercise(widget.exerciseId);
    }
  }

  ExerciseType? _resolveSkeletonType(ExerciseState exerciseState) {
    for (final item in exerciseState.exercises) {
      if (item.id == widget.exerciseId) {
        return item.type;
      }
    }
    final relatedExercises = exerciseState.selectedEquipment?.relatedExercises;
    if (relatedExercises != null) {
      for (final item in relatedExercises) {
        if (item.id == widget.exerciseId) {
          return item.type;
        }
      }
    }
    for (final item in exerciseState.exerciseSelection) {
      if (item.id == widget.exerciseId) {
        return item.type;
      }
    }
    return widget.exerciseType;
  }

  void _toggleFavorite(bool isFavorite) {
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.isLoading || _isDeleting) return;
    cubit.updateExerciseFavorite(widget.exerciseId, !isFavorite);
  }

  Future<void> _deleteExercise() async {
    if (_isDeleting) return;
    final cubit = context.read<ExerciseCubit>();
    await confirmDeleteEntityAndPop(
      context,
      title: 'Delete Exercise',
      content: 'Are you sure you want to delete this exercise? This action cannot be undone.',
      fallbackRoute: Routes.exercises.name,
      successMessage: 'Exercise deleted successfully',
      onDelete: () async {
        setState(() => _isDeleting = true);
        var deleted = false;
        try {
          deleted = await cubit.deleteExercise(widget.exerciseId);
          return deleted;
        } finally {
          if (!deleted && mounted) {
            setState(() => _isDeleting = false);
          }
        }
      },
    );
  }

  Future<void> _openEdit(ExerciseDto exercise) => openEntityEditRoute(
    context,
    routeLocation: Routes.exerciseEdit.name.replaceFirst(
      ':id',
      exercise.id.toString(),
    ),
    fallbackBuilder: () => ExerciseEditScreen.edit(exerciseId: exercise.id),
  );

  Future<void> _duplicateExercise(ExerciseDto exercise) {
    final cubit = context.read<ExerciseCubit>();
    return duplicateEntityAndNavigate<ExerciseDto>(
      context,
      title: 'Duplicate Exercise',
      originalName: exercise.name,
      onDuplicate: (name) => cubit.duplicateExercise(exercise.id, name: name),
      nameOf: (e) => e.name,
      locationOf: (e) => ExerciseDetailScreen.location(e.id, type: e.type),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (previous, current) =>
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          previous.error != current.error &&
          current.error != null,
      listener: (context, state) {
        if (state.error == null) {
          return;
        }
        AppSnackBar.showError(context, state.error!.description);
      },
      builder: (context, exerciseState) {
        final hasMatchingExercise =
            exerciseState.selectedExercise != null &&
            exerciseState.selectedExercise!.id == widget.exerciseId;
        final isSkeletonLoading =
            (exerciseState.isLoading || _isDeleting) && !hasMatchingExercise;

        if (!isSkeletonLoading && !hasMatchingExercise) {
          return AppEntityErrorScreen(
            entityName: 'Exercise',
            title: 'Exercise Not Found',
            errorDescription: exerciseState.error?.description,
          );
        }

        final skeletonType = isSkeletonLoading
            ? _resolveSkeletonType(exerciseState)
            : null;

        if (isSkeletonLoading && skeletonType == null) {
          return const AppScaffold(
            title: "Exercise Details",
            isEntity: false,
            showBackButton: true,
            homeEnabled: false,
            scrollable: true,
            body: AppSkeleton(
              enabled: true,
              child: ExerciseSkeletonPlaceholder(),
            ),
          );
        }

        final exercise = isSkeletonLoading
            ? (skeletonType == ExerciseType.cardio
                  ? _skeletonCardioExercise
                  : _skeletonStrengthExercise)
            : exerciseState.selectedExercise!;

        return AppScaffold(
          title: isSkeletonLoading ? "Exercise Details" : exercise.name,
          isEntity: !isSkeletonLoading,
          showBackButton: true,
          homeEnabled: !(exerciseState.isLoading || _isDeleting),
          scrollable: true,
          body: AppSkeleton(
            enabled: isSkeletonLoading,
            child: Padding(
              padding: EdgeInsets.all(sizes.viewPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Exercise Header
                  ExerciseHeaderCard(
                    exerciseDto: exercise,
                    onFavoriteToggle: () =>
                        _toggleFavorite(exercise.isFavorite),
                  ),

                  SizedBox(height: sizes.betweenSpacing),

                  // Video Player
                  if (exercise.video != null &&
                      exercise.video!.uri.isNotEmpty) ...[
                    AppVideoPlayer(video: exercise.video!),
                    SizedBox(height: sizes.betweenSpacing),
                  ],

                  // Action Buttons
                  if (!isSkeletonLoading &&
                      exercise.type == ExerciseType.strength) ...[
                    AppButtonRow(
                      children: [
                        AppElevatedButton(
                          key: const ValueKey('exercise-log-progress-button'),
                          isLoading: exerciseState.isLoading,
                          onPressed: () {
                            context.push(
                              Routes.exerciseRecords.name.replaceFirst(
                                ":id",
                                exercise.id.toString(),
                              ),
                            );
                          },
                          label: 'Log Progress',
                          icon: Icons.history,
                        ),
                        AppElevatedButton(
                          key: const ValueKey('exercise-create-goal-button'),
                          isLoading: exerciseState.isLoading,
                          isSecondary: true,
                          onPressed: () async {
                            final created = await showAppModal<bool>(
                              context: context,
                              builder: (_) => CreateStrengthGoalModal(
                                exerciseId: exercise.id,
                              ),
                            );
                            if (created == true && context.mounted) {
                              context.push(Routes.exerciseGoals.name);
                            }
                          },
                          label: 'Create Goal',
                          icon: Icons.emoji_events,
                        ),
                      ],
                    ),
                    SizedBox(height: sizes.spacing),
                  ] else if (!isSkeletonLoading &&
                      exercise.type == ExerciseType.cardio) ...[
                    AppButtonRow(
                      children: [
                        AppElevatedButton(
                          key: const ValueKey('exercise-log-progress-button'),
                          isLoading: exerciseState.isLoading,
                          onPressed: () {
                            context.push(
                              Routes.exerciseRecords.name.replaceFirst(
                                ":id",
                                exercise.id.toString(),
                              ),
                            );
                          },
                          label: 'Log Progress',
                          icon: Icons.history,
                        ),
                        AppElevatedButton(
                          key: const ValueKey('exercise-create-goal-button'),
                          isLoading: exerciseState.isLoading,
                          isSecondary: true,
                          onPressed: () async {
                            final cardioDetails =
                                exercise.details as CardioExerciseDetails;
                            final created = await showAppModal<bool>(
                              context: context,
                              builder: (_) => CreateCardioGoalModal(
                                exerciseId: exercise.id,
                                initialMode: cardioDetails.defaultMode,
                                initialUnit: cardioDetails.unit,
                              ),
                            );
                            if (created == true && context.mounted) {
                              context.push(
                                '${Routes.exerciseGoals.name}?type=cardio',
                              );
                            }
                          },
                          label: 'Create Goal',
                          icon: Icons.emoji_events,
                        ),
                      ],
                    ),
                    SizedBox(height: sizes.spacing),
                  ],
                  if (!isSkeletonLoading) ...[
                    AppOutlinedButton(
                      key: const ValueKey('exercise-duplicate-button'),
                      label: 'Duplicate',
                      icon: Icons.copy,
                      fullWidth: true,
                      isLoading: exerciseState.isLoading,
                      onPressed: () => _duplicateExercise(exercise),
                    ),
                    if (exercise.createdBy == CreatedBy.user)
                      SizedBox(height: sizes.spacing),
                  ],
                  if (exercise.createdBy == CreatedBy.user) ...[
                    AppMutationButtons(
                      horizontalPadding: 0,
                      isLoading: exerciseState.isLoading || _isDeleting,
                      onEdit: () => _openEdit(exercise),
                      onDelete: _deleteExercise,
                    ),
                  ],
                  SizedBox(height: sizes.doubleSpacing),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
