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

import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/converters.dart';
import '../../core/utils/formatters.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../widgets/details/editors/exercise_target_editor_data.dart';
import '../widgets/details/editors/exercise_targets_input.dart';
import '../widgets/details/workout_skeleton_placeholder.dart';
import '../widgets/details/workout_target_history_modal.dart';

class WorkoutTargetsScreen extends StatefulWidget {
  static const name = 'workout_targets';

  static String location(int workoutId) => '/workouts/$workoutId/targets';

  final int workoutId;

  const WorkoutTargetsScreen({super.key, required this.workoutId});

  @override
  State<WorkoutTargetsScreen> createState() => _WorkoutTargetsScreenState();
}

class _WorkoutTargetsScreenState extends State<WorkoutTargetsScreen> {
  late final WorkoutCubit _workoutCubit;
  Map<int, Map<int?, WorkoutSetExerciseTargetDto>> _initialBySetExerciseId = {};
  Map<int, List<ExerciseTargetEditorData>> _draftsBySetExerciseId = {};
  int? _hydratedWorkoutId;
  int? _hydratedWorkoutVersion;
  bool _isSaving = false;
  bool _isRefreshingEntry = false;
  bool _entryRefreshFailed = false;
  int _entryRefreshToken = 0;
  int? _pendingEntryRequestId;
  int? _pendingHistoryReconcileSetExerciseId;

  @override
  void initState() {
    super.initState();
    _workoutCubit = context.read<WorkoutCubit>();
    final selected = _workoutCubit.state.selectedWorkout;
    final hasMatchingSelection =
        selected != null && selected.id == widget.workoutId;
    if (hasMatchingSelection) {
      _hydrateFromWorkout(selected);
    }

    _refreshWorkoutTargets(fromInitState: true);
  }

  @override
  void didUpdateWidget(covariant WorkoutTargetsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId) {
      _entryRefreshFailed = false;
      final selected = _workoutCubit.state.selectedWorkout;
      if (selected != null && selected.id == widget.workoutId) {
        _hydrateFromWorkout(selected);
      }
      _refreshWorkoutTargets();
    }
  }

  @override
  void dispose() {
    if (_isRefreshingEntry &&
        _pendingEntryRequestId != null &&
        !_workoutCubit.isClosed) {
      _workoutCubit.cancelSelectedWorkoutRequest(_pendingEntryRequestId!);
    }
    super.dispose();
  }

  void _refreshWorkoutTargets({bool fromInitState = false}) {
    final selected = _workoutCubit.state.selectedWorkout;
    final hasMatchingSelection =
        selected != null && selected.id == widget.workoutId;
    final int token = ++_entryRefreshToken;
    _isRefreshingEntry = true;
    _entryRefreshFailed = false;
    if (!fromInitState && mounted) {
      setState(() {});
    }

    final loadFuture = _workoutCubit.getWorkout(
      widget.workoutId,
      refresh: hasMatchingSelection,
    );
    final int requestId = _workoutCubit.state.selectedWorkoutRequestId;
    _pendingEntryRequestId = requestId;

    final afterSelected = _workoutCubit.state.selectedWorkout;
    if (afterSelected != null && afterSelected.id == widget.workoutId) {
      _hydrateFromWorkout(afterSelected);
    }

    loadFuture.whenComplete(() {
      if (!mounted || _entryRefreshToken != token) return;
      if (_pendingEntryRequestId == requestId) {
        _pendingEntryRequestId = null;
      }
      final refreshed = _workoutCubit.state.selectedWorkout;
      final bool succeeded =
          _workoutCubit.state.selectedWorkoutRequestId == requestId &&
          _workoutCubit.state.error == null &&
          refreshed != null &&
          refreshed.id == widget.workoutId;
      setState(() {
        if (succeeded && !_isSaving) {
          _hydrateFromWorkout(refreshed);
          _entryRefreshFailed = false;
        } else if (!succeeded) {
          _entryRefreshFailed = true;
        }
        _isRefreshingEntry = false;
      });
    });
  }

  void _hydrateFromWorkout(WorkoutDto workout) {
    final initialMap = <int, Map<int?, WorkoutSetExerciseTargetDto>>{};
    final draftsMap = <int, List<ExerciseTargetEditorData>>{};

    for (final set in workout.sets ?? const <WorkoutSetDto>[]) {
      for (final exercise in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        final mainInitial = <int?, WorkoutSetExerciseTargetDto>{};
        for (final target
            in exercise.targets ?? const <WorkoutSetExerciseTargetDto>[]) {
          if (!target.isCleared && target.exerciseId == exercise.exerciseId) {
            mainInitial[target.setNumber] = target;
          }
        }
        initialMap[exercise.id] = mainInitial;
        draftsMap[exercise.id] = extractMainExerciseTargets(
          exercise.targets,
          exercise.exerciseId,
        );
      }
    }

    _initialBySetExerciseId = initialMap;
    _draftsBySetExerciseId = draftsMap;
    _hydratedWorkoutId = workout.id;
    _hydratedWorkoutVersion = workout.version;
  }

  void _reconcileSetExerciseFromWorkout(WorkoutDto workout, int setExerciseId) {
    WorkoutSetExerciseDto? exercise;
    for (final set in workout.sets ?? const <WorkoutSetDto>[]) {
      for (final candidate
          in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        if (candidate.id == setExerciseId) {
          exercise = candidate;
          break;
        }
      }
      if (exercise != null) break;
    }
    if (exercise == null) return;

    final newInitial = <int?, WorkoutSetExerciseTargetDto>{};
    for (final target
        in exercise.targets ?? const <WorkoutSetExerciseTargetDto>[]) {
      if (!target.isCleared && target.exerciseId == exercise.exerciseId) {
        newInitial[target.setNumber] = target;
      }
    }

    final oldInitial = _initialBySetExerciseId[setExerciseId] ?? const {};
    final drafts = List<ExerciseTargetEditorData>.from(
      _draftsBySetExerciseId[setExerciseId] ?? const [],
    );

    for (final setNumber in <int?>{...oldInitial.keys, ...newInitial.keys}) {
      if (oldInitial[setNumber] == newInitial[setNumber]) {
        continue;
      }
      drafts.removeWhere((draft) => draft.setNumber == setNumber);
      final refreshedTarget = newInitial[setNumber];
      if (refreshedTarget != null) {
        drafts.add(
          ExerciseTargetEditorData(
            setNumber: setNumber,
            targetReps: refreshedTarget.targetReps!,
            targetWeight: refreshedTarget.targetWeight!,
          ),
        );
      }
    }

    drafts.sort((a, b) {
      if (a.setNumber == null && b.setNumber == null) return 0;
      if (a.setNumber == null) return -1;
      if (b.setNumber == null) return 1;
      return a.setNumber!.compareTo(b.setNumber!);
    });

    _initialBySetExerciseId[setExerciseId] = newInitial;
    _draftsBySetExerciseId[setExerciseId] = drafts;
  }

  Future<void> _onSave(WorkoutDto workout) async {
    if (_isSaving ||
        _isRefreshingEntry ||
        _entryRefreshFailed ||
        _workoutCubit.state.targetRefreshFailed) {
      return;
    }

    for (final drafts in _draftsBySetExerciseId.values) {
      if (drafts.any((target) => target.targetReps <= 0)) {
        AppSnackBar.showError(context, 'Target reps must be greater than 0.');
        return;
      }
    }

    final changes = <WorkoutSetExerciseTargetUpsertInput>[];

    for (final set in workout.sets ?? const <WorkoutSetDto>[]) {
      for (final exercise in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        final initialBySetNumber =
            _initialBySetExerciseId[exercise.id] ?? const {};
        final drafts = _draftsBySetExerciseId[exercise.id] ?? const [];

        for (final draft in drafts) {
          final existing = initialBySetNumber[draft.setNumber];
          if (existing == null ||
              existing.targetReps != draft.targetReps ||
              existing.targetWeight != draft.targetWeight) {
            changes.add(
              WorkoutSetExerciseTargetUpsertInput(
                workoutSetExerciseId: exercise.id,
                exerciseId: exercise.exerciseId,
                setNumber: draft.setNumber,
                targetReps: draft.targetReps,
                targetWeight: draft.targetWeight,
                effectiveFrom: null,
              ),
            );
          }
        }

        final draftSetNumbers = {for (final draft in drafts) draft.setNumber};
        for (final entry in initialBySetNumber.entries) {
          if (!draftSetNumbers.contains(entry.key)) {
            changes.add(
              WorkoutSetExerciseTargetUpsertInput.clear(
                workoutSetExerciseId: exercise.id,
                exerciseId: exercise.exerciseId,
                setNumber: entry.key,
                effectiveFrom: null,
              ),
            );
          }
        }
      }
    }

    if (changes.isEmpty) {
      if (context.canPop()) {
        context.pop();
      }
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final cubit = context.read<WorkoutCubit>();
    final ok = await cubit.upsertWorkoutTargets(
      workoutId: widget.workoutId,
      targets: changes,
    );
    if (!ok) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
      return;
    }

    if (mounted) {
      if (context.canPop()) {
        context.pop();
        setState(() {
          _isSaving = false;
        });
      } else {
        final refreshed = cubit.state.selectedWorkout;
        setState(() {
          if (refreshed != null && refreshed.id == widget.workoutId) {
            _hydrateFromWorkout(refreshed);
          }
          _isSaving = false;
        });
      }
    }
  }

  String _formatSetRounds(WorkoutSetDto set) {
    if (set.maxSets != null && set.maxSets! > set.minSets) {
      return '${set.minSets}–${set.maxSets}×';
    }
    return '${set.minSets}×';
  }

  String _formatSetRest(WorkoutSetDto set) {
    final base = Converters.formatDuration(set.recommendedRestSecs);
    if (set.maxRestSecs != null && set.maxRestSecs! > set.recommendedRestSecs) {
      return '$base–${Converters.formatDuration(set.maxRestSecs!)}';
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final units = resolveProfileUnits(context);
    final route = ModalRoute.of(context);

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          (route?.isCurrent ?? true) &&
          (previous.selectedWorkout != current.selectedWorkout ||
              previous.isLoading != current.isLoading ||
              (previous.isSavingTargets && !current.isSavingTargets) ||
              (previous.error != current.error && current.error != null)),
      listener: (context, state) {
        if (!state.isLoading && state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
          return;
        }

        final selected = state.selectedWorkout;
        if (!_isSaving &&
            !state.isSavingTargets &&
            selected != null &&
            selected.id == widget.workoutId &&
            _pendingHistoryReconcileSetExerciseId != null) {
          final setExId = _pendingHistoryReconcileSetExerciseId!;
          _pendingHistoryReconcileSetExerciseId = null;
          setState(() {
            _reconcileSetExerciseFromWorkout(selected, setExId);
          });
          return;
        }

        if (!_isSaving &&
            selected != null &&
            selected.id == widget.workoutId &&
            (_hydratedWorkoutId != selected.id ||
                _hydratedWorkoutVersion != selected.version)) {
          setState(() {
            _hydrateFromWorkout(selected);
          });
        }
      },
      builder: (context, state) {
        final workout = state.selectedWorkout;
        final isSkeletonLoading =
            state.isLoading &&
            (workout == null || workout.id != widget.workoutId);

        if (isSkeletonLoading) {
          return const AppScaffold(
            title: 'Targets',
            showBackButton: true,
            showHomeButton: false,
            isEntity: true,
            scrollable: true,
            body: AppSkeleton(
              enabled: true,
              child: WorkoutSkeletonPlaceholder(sectionTitle: 'Targets'),
            ),
          );
        }

        if (workout == null || workout.id != widget.workoutId) {
          return AppEntityErrorScreen(
            entityName: 'Workout',
            title: 'Targets',
            errorDescription: state.error?.description,
          );
        }

        if (workout.isCardio) {
          return AppScaffold(
            title: workout.name,
            showHomeButton: false,
            isEntity: true,
            scrollable: true,
            body: Padding(
              padding: EdgeInsets.all(sizes.viewPadding),
              child: const AppEmptyState(
                title: 'Strength workouts only',
                subtitle: 'Targets are only available for strength workouts.',
                icon: Icons.track_changes,
              ),
            ),
          );
        }

        final sets = workout.sets ?? const <WorkoutSetDto>[];
        if (sets.isEmpty) {
          return AppScaffold(
            title: workout.name,
            showHomeButton: false,
            isEntity: true,
            scrollable: true,
            body: Padding(
              padding: EdgeInsets.all(sizes.viewPadding),
              child: const AppEmptyState(
                title: 'No sets yet',
                subtitle:
                    'Add exercises to this workout before setting targets.',
                icon: Icons.fitness_center,
              ),
            ),
          );
        }

        final isBusy = _isSaving || _isRefreshingEntry || state.isSavingTargets;
        final bool needsSyncRetry =
            state.targetRefreshFailed || _entryRefreshFailed;
        final isSyncBlocked = isBusy || needsSyncRetry;

        return AppScaffold(
          title: '${workout.name} Targets',
          showHomeButton: false,
          isEntity: true,
          scrollable: false,
          body: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.all(sizes.viewPadding),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    if (needsSyncRetry)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: sizes.spacing),
                          child: AppCallout(
                            tone: AppCalloutTone.warning,
                            icon: Icons.sync_problem,
                            message:
                                _entryRefreshFailed &&
                                    !state.targetRefreshFailed
                                ? 'Failed to refresh current targets. Retry sync before editing or saving.'
                                : 'Targets were saved, but refreshing the latest values failed. Retry sync before making further changes.',
                            action: AppOutlinedButton(
                              label: 'Retry sync',
                              icon: Icons.refresh,
                              isDense: true,
                              onPressed: _isRefreshingEntry
                                  ? null
                                  : _refreshWorkoutTargets,
                            ),
                          ),
                        ),
                      ),
                    SliverList.builder(
                      itemCount: sets.length,
                      itemBuilder: (context, setIdx) => Padding(
                        padding: EdgeInsets.only(
                          bottom: setIdx < sets.length - 1 ? sizes.spacing : 0,
                        ),
                        child: _SetTargetsCard(
                          key: ValueKey(sets[setIdx].id),
                          set: sets[setIdx],
                          setNumber: setIdx + 1,
                          roundsText: _formatSetRounds(sets[setIdx]),
                          restText: _formatSetRest(sets[setIdx]),
                          draftsBySetExerciseId: _draftsBySetExerciseId,
                          units: units,
                          isLoading: isSyncBlocked,
                          onDraftChanged: (setExerciseId, updatedTargets) {
                            setState(() {
                              _draftsBySetExerciseId[setExerciseId] =
                                  updatedTargets;
                            });
                          },
                          onOpenHistory: (exercise) async {
                            final workoutCubit = context.read<WorkoutCubit>();
                            _pendingHistoryReconcileSetExerciseId = exercise.id;
                            await showAppModal<void>(
                              context: context,
                              builder: (_) => WorkoutTargetHistoryModal(
                                workoutId: workout.id,
                                workoutSetExerciseId: exercise.id,
                                primaryExerciseId: exercise.exerciseId,
                                exerciseName:
                                    exercise.exercise?.name ?? 'Exercise',
                                units: units,
                              ),
                            );
                            if (!mounted) return;
                            if (workoutCubit.state.isSavingTargets) return;
                            _pendingHistoryReconcileSetExerciseId = null;
                            final refreshed =
                                workoutCubit.state.selectedWorkout;
                            if (refreshed != null &&
                                refreshed.id == widget.workoutId) {
                              setState(() {
                                _reconcileSetExerciseFromWorkout(
                                  refreshed,
                                  exercise.id,
                                );
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(top: sizes.betweenSpacing),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppSaveButtons(
                              isLoading: isBusy,
                              onCancel: isBusy
                                  ? null
                                  : () {
                                      if (context.canPop()) {
                                        context.pop();
                                      }
                                    },
                              onSave: isSyncBlocked
                                  ? null
                                  : () => _onSave(workout),
                            ),
                            SizedBox(height: sizes.spacing),
                            Text(
                              'Changes take effect immediately and leave past workout history unchanged.',
                              style: TextStyle(
                                fontSize: sizes.smallFontSize,
                                color: colors.textSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SetTargetsCard extends StatefulWidget {
  final WorkoutSetDto set;
  final int setNumber;
  final String roundsText;
  final String restText;
  final Map<int, List<ExerciseTargetEditorData>> draftsBySetExerciseId;
  final Units units;
  final bool isLoading;
  final void Function(int setExerciseId, List<ExerciseTargetEditorData> targets)
  onDraftChanged;
  final ValueChanged<WorkoutSetExerciseDto> onOpenHistory;

  const _SetTargetsCard({
    super.key,
    required this.set,
    required this.setNumber,
    required this.roundsText,
    required this.restText,
    required this.draftsBySetExerciseId,
    required this.units,
    required this.isLoading,
    required this.onDraftChanged,
    required this.onOpenHistory,
  });

  @override
  State<_SetTargetsCard> createState() => _SetTargetsCardState();
}

class _SetTargetsCardState extends State<_SetTargetsCard>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sizes = context.appSizes;
    final colors = context.appColors;
    final set = widget.set;
    final setNumber = widget.setNumber;
    final roundsText = widget.roundsText;
    final restText = widget.restText;
    final draftsBySetExerciseId = widget.draftsBySetExerciseId;
    final units = widget.units;
    final isLoading = widget.isLoading;
    final onDraftChanged = widget.onDraftChanged;
    final onOpenHistory = widget.onOpenHistory;
    final exercises = set.exercises ?? const <WorkoutSetExerciseDto>[];
    final maxAllowed = effectiveMaxSets(set.minSets, set.maxSets);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppDetailNumber(number: setNumber, large: true),
              SizedBox(width: sizes.spacing),
              Expanded(
                child: Wrap(
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SetTypeBadge(setType: set.setType),
                    Text(
                      roundsText,
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      restText,
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (int i = 0; i < exercises.length; i++) ...[
            SizedBox(height: sizes.halfSpacing),
            AppDivider(color: colors.borderSubtle),
            SizedBox(height: sizes.halfSpacing),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercises[i].exercise?.name ?? 'Unknown Exercise',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${Formatters.formatReps(minReps: exercises[i].minReps, maxReps: exercises[i].maxReps, toMax: exercises[i].toMaxReps)} reps',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIconButton(
                  icon: Icons.history,
                  tooltip: 'Target history',
                  isLoading: isLoading,
                  onPressed: () => onOpenHistory(exercises[i]),
                ),
              ],
            ),
            SizedBox(height: sizes.halfSpacing),
            ExerciseTargetsInput(
              targets: draftsBySetExerciseId[exercises[i].id] ?? const [],
              maxAllowedSets: maxAllowed,
              minReps: exercises[i].minReps > 0 ? exercises[i].minReps : 1,
              maxReps: exercises[i].maxReps,
              toMaxReps: exercises[i].toMaxReps,
              units: units,
              isLoading: isLoading,
              initiallyExpanded: true,
              onChanged: (updated) => onDraftChanged(exercises[i].id, updated),
            ),
          ],
        ],
      ),
    );
  }
}
