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

import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../../data/utils/json_data.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../widgets/details/editors/exercise_target_editor_data.dart';
import '../widgets/details/empty_sets_card.dart';
import '../widgets/details/workout_block_strip.dart';
import '../widgets/details/workout_cardio_set_card.dart';
import '../widgets/details/workout_header_card.dart';
import '../widgets/details/workout_set_card.dart';
import '../widgets/details/workout_skeleton_placeholder.dart';
import './workout_history_screen.dart';
import './workout_targets_screen.dart';

const _skeletonExercise = ExerciseDto(
  id: 0,
  name: 'Loading Exercise Name',
  description: '',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.push,
    muscles: TargetMuscles(primary: {}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  createdBy: CreatedBy.system,
);

const _skeletonCardioExercise = ExerciseDto(
  id: 0,
  name: 'Loading Cardio Exercise',
  description: '',
  details: CardioExerciseDetails(
    defaultMode: CardioBaseMode.time,
    unitType: CardioUnitType.distance,
    unit: 'km',
  ),
  createdBy: CreatedBy.system,
);

const _skeletonCardioWorkout = WorkoutDto(
  id: 0,
  name: 'Loading Cardio Workout',
  description: 'Loading workout description placeholder...',
  muscleGroups: {},
  muscles: TargetMuscles(primary: {}, secondary: {}),
  difficulty: Difficulty.beginner,
  version: 1,
  isFavorite: false,
  totalSets: 4,
  totalReps: 0,
  editorType: EditorType.cardio,
  createdBy: CreatedBy.system,
  cardioSets: [
    WorkoutCardioSetDto(
      id: -1,
      position: 1,
      setType: CardioSetType.constant,
      restSecs: 60,
      rounds: 1,
      exercises: [
        WorkoutCardioSetExerciseDto(
          id: -1,
          position: 1,
          exerciseId: 0,
          restSecs: 0,
          mode: CardioBaseMode.time,
          quantity: 1200,
          exercise: _skeletonCardioExercise,
        ),
      ],
    ),
    WorkoutCardioSetDto(
      id: -2,
      position: 2,
      setType: CardioSetType.interval,
      restSecs: 90,
      rounds: 3,
      exercises: [
        WorkoutCardioSetExerciseDto(
          id: -2,
          position: 1,
          exerciseId: 0,
          restSecs: 30,
          mode: CardioBaseMode.time,
          quantity: 180,
          exercise: _skeletonCardioExercise,
        ),
      ],
    ),
  ],
);

const _skeletonWorkout = WorkoutDto(
  id: 0,
  name: 'Loading Workout Name',
  description: 'Loading workout description placeholder...',
  muscleGroups: {MuscleGroup.push},
  muscles: TargetMuscles(primary: {}, secondary: {}),
  difficulty: Difficulty.beginner,
  version: 1,
  isFavorite: false,
  totalSets: 9,
  totalReps: 90,
  editorType: EditorType.advanced,
  createdBy: CreatedBy.system,
  sets: [
    WorkoutSetDto(
      id: -1,
      position: 1,
      setType: WorkoutSetType.standard,
      minSets: 3,
      recommendedRestSecs: 90,
      totalExercises: 1,
      totalReps: 30,
      exercises: [
        WorkoutSetExerciseDto(
          id: -1,
          position: 1,
          minReps: 8,
          maxReps: 12,
          exerciseId: 0,
          toMaxReps: false,
          exercise: _skeletonExercise,
        ),
      ],
    ),
    WorkoutSetDto(
      id: -2,
      position: 2,
      setType: WorkoutSetType.standard,
      minSets: 3,
      recommendedRestSecs: 90,
      totalExercises: 1,
      totalReps: 30,
      exercises: [
        WorkoutSetExerciseDto(
          id: -2,
          position: 1,
          minReps: 8,
          maxReps: 12,
          exerciseId: 0,
          toMaxReps: false,
          exercise: _skeletonExercise,
        ),
      ],
    ),
    WorkoutSetDto(
      id: -3,
      position: 3,
      setType: WorkoutSetType.standard,
      minSets: 3,
      recommendedRestSecs: 90,
      totalExercises: 1,
      totalReps: 30,
      exercises: [
        WorkoutSetExerciseDto(
          id: -3,
          position: 1,
          minReps: 8,
          maxReps: 12,
          exerciseId: 0,
          toMaxReps: false,
          exercise: _skeletonExercise,
        ),
      ],
    ),
  ],
);

class WorkoutDetailScreen extends StatefulWidget {
  static const name = "workout-detail";

  final int workoutId;

  const WorkoutDetailScreen({super.key, required this.workoutId});

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _blockKeys = {};
  int? _selectedBlockIndex;
  int _jumpGeneration = 0;

  GlobalKey _getBlockKey(int setId) {
    return _blockKeys.putIfAbsent(setId, () => GlobalKey());
  }

  Future<void> _jumpToBlock(int index, List<WorkoutSetDto> sets) async {
    if (sets.isEmpty || index < 0 || index >= sets.length) return;
    final generation = ++_jumpGeneration;
    final targetKey = _getBlockKey(sets[index].id);
    var blockContext = targetKey.currentContext;

    if (blockContext == null && _scrollController.hasClients) {
      final position = _scrollController.position;
      final maxExtent = position.maxScrollExtent;
      final fraction = sets.length <= 1 ? 0.0 : index / (sets.length - 1);
      _scrollController.jumpTo((maxExtent * fraction).clamp(0.0, maxExtent));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || generation != _jumpGeneration) return;
      blockContext = targetKey.currentContext;

      final maxAttempts = math.min(40, math.max(10, sets.length * 2));
      for (
        var attempt = 0;
        attempt < maxAttempts && blockContext == null;
        attempt++
      ) {
        if (!_scrollController.hasClients) return;
        final pos = _scrollController.position;
        final mountedIdx = sets.indexWhere(
          (s) => _blockKeys[s.id]?.currentContext != null,
        );
        final dir = mountedIdx >= 0
            ? (mountedIdx > index ? -1.0 : 1.0)
            : (pos.pixels >= pos.maxScrollExtent - 1.0 ? -1.0 : 1.0);
        final nextOffset = (pos.pixels + dir * pos.viewportDimension * 0.75)
            .clamp(0.0, pos.maxScrollExtent);
        if ((nextOffset - pos.pixels).abs() < 1.0) break;
        _scrollController.jumpTo(nextOffset);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || generation != _jumpGeneration) return;
        blockContext = targetKey.currentContext;
      }
    }
    if (blockContext != null &&
        blockContext.mounted &&
        generation == _jumpGeneration) {
      setState(() => _selectedBlockIndex = index);
      await Scrollable.ensureVisible(
        blockContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: 0.1,
      );
    }
  }

  @override
  void dispose() {
    _jumpGeneration++;
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    context.read<WorkoutCubit>().getWorkout(widget.workoutId);
  }

  @override
  void didUpdateWidget(covariant WorkoutDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workoutId != oldWidget.workoutId) {
      _jumpGeneration++;
      _blockKeys.clear();
      _selectedBlockIndex = null;
      context.read<WorkoutCubit>().getWorkout(widget.workoutId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final units = resolveProfileUnits(context);
    final route = ModalRoute.of(context);

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          (previous.selectedWorkout?.sets != current.selectedWorkout?.sets) ||
          ((route?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null),
      listener: (context, workoutState) {
        if (!workoutState.isDetailLoading) {
          final currentSets = workoutState.selectedWorkout?.sets ?? const [];
          if (_blockKeys.isNotEmpty) {
            final activeIds = <int>{for (final s in currentSets) s.id};
            _blockKeys.removeWhere((id, _) => !activeIds.contains(id));
          }
          if (_selectedBlockIndex != null &&
              _selectedBlockIndex! >= currentSets.length) {
            setState(() {
              _selectedBlockIndex = currentSets.isEmpty
                  ? null
                  : currentSets.length - 1;
            });
          }
        }

        if (workoutState.isDetailLoading) {
          return;
        }

        if ((route?.isCurrent ?? true) && workoutState.error != null) {
          AppSnackBar.showError(context, workoutState.error!.description);
          return;
        }
      },
      buildWhen: (previous, current) {
        if (!(route?.isCurrent ?? true) &&
            current.selectedWorkout?.id != widget.workoutId) {
          return false;
        }
        return previous.selectedWorkout != current.selectedWorkout ||
            previous.isDetailLoading != current.isDetailLoading ||
            previous.error != current.error ||
            (current.selectedWorkout?.id != widget.workoutId &&
                previous.workouts != current.workouts);
      },
      builder: (context, workoutState) {
        final isSkeletonLoading =
            workoutState.isDetailLoading &&
            (workoutState.selectedWorkout == null ||
                workoutState.selectedWorkout!.id != widget.workoutId);

        if (!isSkeletonLoading &&
            (workoutState.selectedWorkout == null ||
                workoutState.selectedWorkout!.id != widget.workoutId)) {
          return AppEntityErrorScreen(
            entityName: 'Workout',
            errorDescription: workoutState.error?.description,
          );
        }

        WorkoutDto? cachedWorkout;
        for (final item in workoutState.workouts) {
          if (item.id == widget.workoutId) {
            cachedWorkout = item;
            break;
          }
        }

        if (isSkeletonLoading && cachedWorkout == null) {
          return const AppScaffold(
            title: "Workout details",
            isEntity: false,
            homeEnabled: false,
            scrollable: true,
            body: AppSkeleton(
              enabled: true,
              child: WorkoutSkeletonPlaceholder(
                sectionTitle: 'Workout Structure',
              ),
            ),
          );
        }

        final workout = isSkeletonLoading
            ? (cachedWorkout!.isCardio
                  ? _skeletonCardioWorkout
                  : _skeletonWorkout)
            : workoutState.selectedWorkout!;
        final sets = workout.sets ?? const [];
        final cardioSets = workout.cardioSets ?? const [];
        final hasNoSets = workout.isCardio ? cardioSets.isEmpty : sets.isEmpty;

        void showDeleteDialog() {
          showAppConfirmationDialog(
            context: context,
            title: 'Delete Workout',
            icon: Icons.delete,
            content: 'Are you sure you want to delete this workout? This action cannot be undone.',
            confirmLabel: 'Delete',
            isDestructive: true,
            onConfirm: () {
              final cubit = context.read<WorkoutCubit>();
              context.pop();
              cubit.deleteWorkout(widget.workoutId);
            },
          );
        }

        Future<void> showDuplicateDialog() async {
          if (isSkeletonLoading) return;
          final workoutCubit = context.read<WorkoutCubit>();
          final duplicated = await showDuplicateEntityModal<WorkoutDto>(
            context: context,
            title: 'Duplicate Workout',
            originalName: workout.name,
            onDuplicate: (customName) =>
                workoutCubit.duplicateWorkout(workout.id, name: customName),
          );
          if (duplicated == null || !context.mounted) return;
          AppSnackBar.showSuccess(context, 'Duplicated "${duplicated.name}"');
          context.pushReplacement('/workouts/${duplicated.id}');
        }

        return AppScaffold(
          title: isSkeletonLoading ? "Workout details" : workout.name,
          isEntity: !isSkeletonLoading,
          homeEnabled: !isSkeletonLoading,
          scrollable: false,
          body: AppSkeleton(
            enabled: isSkeletonLoading,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.all(sizes.viewPadding),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            WorkoutHeaderCard(
                              workoutDto: workout,
                              actionButtonPress: () {
                                if (workoutState.isDetailLoading) return;
                                context
                                    .read<WorkoutCubit>()
                                    .updateWorkoutFavorite(
                                      workout.id,
                                      !workout.isFavorite,
                                    );
                              },
                            ),
                            SizedBox(height: sizes.betweenSpacing),
                            Text(
                              'Workout Structure',
                              style: TextStyle(
                                fontSize: sizes.titleFontSize,
                                fontWeight: FontWeight.bold,
                                color: colors.textMuted,
                              ),
                            ),
                            SizedBox(height: sizes.spacing),
                            if (!workout.isCardio && sets.length >= 4) ...[
                              WorkoutBlockStrip(
                                sets: sets,
                                selectedBlockIndex: _selectedBlockIndex,
                                onSelectBlock: (index) =>
                                    _jumpToBlock(index, sets),
                              ),
                              SizedBox(height: sizes.spacing),
                            ],
                          ],
                        ),
                      ),
                      if (hasNoSets)
                        const SliverToBoxAdapter(child: EmptySetsCard())
                      else if (workout.isCardio)
                        SliverList.builder(
                          itemCount: cardioSets.length,
                          itemBuilder: (context, index) => Padding(
                            padding: EdgeInsets.only(
                              bottom: index < cardioSets.length - 1
                                  ? sizes.spacing
                                  : 0,
                            ),
                            child: WorkoutCardioSetCard(
                              set: cardioSets[index],
                              setNumber: index + 1,
                            ),
                          ),
                        )
                      else
                        SliverList.builder(
                          itemCount: sets.length,
                          itemBuilder: (context, index) {
                            final set = sets[index];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: index < sets.length - 1
                                    ? sizes.spacing
                                    : 0,
                              ),
                              child: WorkoutSetCard(
                                key: !isSkeletonLoading && sets.length >= 4
                                    ? _getBlockKey(set.id)
                                    : null,
                                set: set,
                                setNumber: index + 1,
                                units: units,
                                isSelected:
                                    sets.length >= 4 &&
                                    _selectedBlockIndex == index,
                              ),
                            );
                          },
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(top: sizes.viewPadding),
                          child: AppActionButtons(
                            isLoading: workoutState.isDetailLoading,
                            showMutationButtons:
                                workout.createdBy == CreatedBy.user,
                            onStart: () =>
                                context.push("/workouts/${workout.id}/active"),
                            onEdit: () =>
                                context.push('/workouts/${workout.id}/edit'),
                            onHistory: () async {
                              await context.push(
                                WorkoutHistoryScreen.location(
                                  workoutId: workout.id,
                                  version: workout.version,
                                ),
                              );
                              if (!context.mounted) return;
                              context.read<WorkoutCubit>().getWorkout(
                                workout.id,
                                refresh: true,
                              );
                            },
                            onSecondaryAction:
                                !workout.isCardio && sets.isNotEmpty
                                ? () {
                                    if (isSkeletonLoading) return;
                                    context.push(
                                      WorkoutTargetsScreen.location(workout.id),
                                    );
                                  }
                                : null,
                            secondaryActionLabel: 'Targets',
                            secondaryActionIcon: Icons.track_changes,
                            onDuplicate: showDuplicateDialog,
                            onDelete: showDeleteDialog,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
