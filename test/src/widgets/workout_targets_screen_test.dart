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

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/common.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_targets_input.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_set_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _RecordingWorkoutCubit extends WorkoutCubit {
  _RecordingWorkoutCubit(
    WorkoutDto workout, {
    List<WorkoutSetExerciseTargetDto> historyEntries = const [],
    int? historyTotal,
    this.onDeleteTarget,
    this.refreshedWorkout,
    this.getWorkoutCompleter,
    this.deleteCompleter,
    this.updateSelectedOnUpsert = false,
    this.simulateRefreshFailureOnUpsert = false,
    this.simulateGetWorkoutError = false,
    Set<int>? failHistoryOffsets,
  }) : _workout = workout,
       _historyEntries = List<WorkoutSetExerciseTargetDto>.from(historyEntries),
       _historyTotal = historyTotal ?? historyEntries.length,
       failHistoryOffsets = failHistoryOffsets ?? <int>{},
       super(workoutRepository: WorkoutRepository.create());

  final WorkoutDto _workout;
  final List<WorkoutSetExerciseTargetDto> _historyEntries;
  int _historyTotal;
  final WorkoutDto? Function(int targetId, WorkoutDto current)? onDeleteTarget;
  final WorkoutDto? refreshedWorkout;
  final Completer<void>? getWorkoutCompleter;
  final Completer<void>? deleteCompleter;
  final bool updateSelectedOnUpsert;
  bool simulateRefreshFailureOnUpsert;
  bool simulateGetWorkoutError;
  final Set<int> failHistoryOffsets;

  List<WorkoutSetExerciseTargetUpsertInput>? lastUpserts;
  final List<int> deletedTargetIds = [];
  int getWorkoutCalls = 0;
  bool? lastRefresh;
  int? lastTargetsAsOf;
  int upsertCalls = 0;
  int deleteCalls = 0;
  int historyCalls = 0;
  int? lastHistoryOffset;
  int clearHistoryCalls = 0;

  @override
  Future<void> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
  }) async {
    getWorkoutCalls++;
    lastRefresh = refresh;
    lastTargetsAsOf = targetsAsOf;
    if (getWorkoutCompleter != null && !getWorkoutCompleter!.isCompleted) {
      await getWorkoutCompleter!.future;
    }
    if (simulateGetWorkoutError) {
      simulateGetWorkoutError = false;
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to refresh targets',
            ),
          ),
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        selectedWorkout: Nullable(refreshedWorkout ?? _workout),
        isLoading: false,
        targetRefreshFailed: false,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<bool> upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) async {
    upsertCalls++;
    lastUpserts = targets;
    if (simulateRefreshFailureOnUpsert) {
      simulateRefreshFailureOnUpsert = false;
      emit(
        state.copyWith(
          isSavingTargets: false,
          targetRefreshFailed: true,
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Active target refresh failed',
            ),
          ),
        ),
      );
      return false;
    }
    if (updateSelectedOnUpsert) {
      final current = state.selectedWorkout ?? _workout;
      final updatedSets = current.sets?.map((s) {
        final exercises = s.exercises;
        if (exercises == null) return s;
        return s.copyWith(
          exercises: Nullable(
            exercises.map((se) {
              final matching = targets
                  .where((t) => t.workoutSetExerciseId == se.id)
                  .toList();
              if (matching.isEmpty) return se;
              final nextTargets = List<WorkoutSetExerciseTargetDto>.from(
                se.targets ?? const [],
              );
              for (final input in matching) {
                final exId = input.exerciseId ?? se.exerciseId;
                nextTargets.removeWhere(
                  (existing) =>
                      existing.exerciseId == exId &&
                      existing.setNumber == input.setNumber,
                );
                if (!input.isClear) {
                  nextTargets.add(
                    WorkoutSetExerciseTargetDto(
                      id: 9000 + nextTargets.length,
                      workoutSetExerciseId: se.id,
                      exerciseId: exId,
                      setNumber: input.setNumber,
                      targetReps: input.targetReps!,
                      targetWeight: input.targetWeight!,
                      effectiveFrom: input.effectiveFrom ?? 1700000000,
                    ),
                  );
                }
              }
              return se.copyWith(
                targets: Nullable(nextTargets.isEmpty ? null : nextTargets),
              );
            }).toList(),
          ),
        );
      }).toList();
      emit(
        state.copyWith(
          selectedWorkout: Nullable(
            current.copyWith(sets: Nullable(updatedSets)),
          ),
        ),
      );
    }
    return true;
  }

  @override
  Future<bool> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) async {
    deleteCalls++;
    deletedTargetIds.add(targetId);
    if (deleteCompleter != null && !deleteCompleter!.isCompleted) {
      emit(state.copyWith(isSavingTargets: true, error: const Nullable(null)));
      await deleteCompleter!.future;
    }
    _historyEntries.removeWhere((e) => e.id == targetId);
    _historyTotal = _historyEntries.length;
    final current = state.selectedWorkout ?? _workout;
    final nextWorkout = onDeleteTarget?.call(targetId, current);
    final query = state.targetHistoryQuery;
    if (query != null) {
      int nextOffset = query.offset;
      var pageItems = _historyEntries
          .skip(nextOffset)
          .take(query.limit)
          .toList();
      if (pageItems.isEmpty &&
          _historyTotal > 0 &&
          nextOffset >= _historyTotal) {
        nextOffset = ((_historyTotal - 1) ~/ query.limit) * query.limit;
        pageItems = _historyEntries.skip(nextOffset).take(query.limit).toList();
      }
      emit(
        state.copyWith(
          selectedWorkout: nextWorkout != null ? Nullable(nextWorkout) : null,
          targetHistoryQuery: Nullable(
            query.copyWith(offset: nextOffset, total: _historyTotal),
          ),
          targetHistory: pageItems,
          isLoadingTargetHistory: false,
          isSavingTargets: false,
        ),
      );
    } else if (nextWorkout != null) {
      emit(
        state.copyWith(
          selectedWorkout: Nullable(nextWorkout),
          isSavingTargets: false,
        ),
      );
    } else {
      emit(state.copyWith(isSavingTargets: false));
    }
    return true;
  }

  @override
  Future<void> getWorkoutSetExerciseTargetHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    historyCalls++;
    lastHistoryOffset = offset;
    final historyQuery = WorkoutTargetHistoryQuery(
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      filterBySetNumber: setNumber != null,
      setNumber: setNumber?.value,
      limit: limit,
      offset: offset,
      total: _historyTotal,
    );
    if (failHistoryOffsets.remove(offset)) {
      const errState = ErrorState(
        type: 'operationFailure',
        description: 'History page failed',
      );
      emit(
        state.copyWith(
          targetHistoryQuery: Nullable(historyQuery),
          isLoadingTargetHistory: false,
          targetHistoryError: const Nullable(errState),
          error: const Nullable(errState),
        ),
      );
      return;
    }
    final pageItems = _historyEntries.skip(offset).take(limit).toList();
    emit(
      state.copyWith(
        targetHistoryQuery: Nullable(historyQuery),
        targetHistory: pageItems,
        isLoadingTargetHistory: false,
        targetHistoryError: const Nullable(null),
        error: const Nullable(null),
      ),
    );
  }

  @override
  void clearTargetHistory() {
    clearHistoryCalls++;
    super.clearTargetHistory();
  }
}

class _StubProfileCubit extends ProfileCubit {
  _StubProfileCubit(Units units)
    : super(profileRepository: ProfileRepository.create()) {
    emit(
      state.copyWith(
        system: Nullable(
          SystemDto(
            id: 1,
            units: units,
            theme: ThemeType.light,
            initialSetup: SetUpStatus.completed,
            notificationsOn: false,
          ),
        ),
        isInitiated: true,
      ),
    );
  }
}

void main() {
  const emptyMuscles = TargetMuscles(primary: {}, secondary: {});
  const benchPress = ExerciseDto(
    id: 101,
    name: 'Bench Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );
  const inclinePress = ExerciseDto(
    id: 102,
    name: 'Incline Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );
  const dumbbellFly = ExerciseDto(
    id: 103,
    name: 'Dumbbell Fly',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );
  const runningExercise = ExerciseDto(
    id: 104,
    name: 'Running',
    description: '',
    details: CardioExerciseDetails(
      defaultMode: CardioBaseMode.time,
      unitType: CardioUnitType.distance,
      unit: 'km',
    ),
    createdBy: CreatedBy.system,
  );

  WorkoutDto buildStrengthWorkout({
    CreatedBy createdBy = CreatedBy.system,
    List<WorkoutSetExerciseTargetDto>? firstTargets,
  }) {
    return WorkoutDto(
      id: 1,
      name: 'Push Day',
      muscleGroups: const {MuscleGroup.push},
      muscles: emptyMuscles,
      difficulty: Difficulty.intermediate,
      version: 1,
      isFavorite: false,
      totalSets: 6,
      totalReps: 60,
      editorType: EditorType.advanced,
      createdBy: createdBy,
      sets: [
        WorkoutSetDto(
          id: 10,
          position: 1,
          setType: WorkoutSetType.superSet,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 2,
          totalReps: 60,
          exercises: [
            WorkoutSetExerciseDto(
              id: 100,
              position: 1,
              exerciseId: 101,
              minReps: 8,
              maxReps: 10,
              toMaxReps: false,
              exercise: benchPress,
              options: const [
                WorkoutSetExerciseOptionDto(
                  id: 1000,
                  workoutSetExerciseId: 100,
                  exerciseId: 102,
                  position: 1,
                  exercise: inclinePress,
                ),
              ],
              targets: firstTargets,
            ),
            const WorkoutSetExerciseDto(
              id: 101,
              position: 2,
              exerciseId: 103,
              minReps: 12,
              maxReps: 15,
              toMaxReps: false,
              exercise: dumbbellFly,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> pumpWithRouter(
    WidgetTester tester, {
    required WorkoutCubit workoutCubit,
    ProfileCubit? profileCubit,
    String initialLocation = '/workouts/1',
    Size surfaceSize = const Size(420, 900),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/workouts/:id',
          builder: (_, state) => WorkoutDetailScreen(
            workoutId: int.parse(state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/workouts/:id/targets',
          builder: (_, state) => WorkoutTargetsScreen(
            workoutId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    final app = MaterialApp.router(
      routerConfig: router,
      builder: (_, child) => MediaQuery(
        data: MediaQueryData(
          size: surfaceSize,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
    );

    await tester.pumpWidget(
      profileCubit != null
          ? MultiBlocProvider(
              providers: [
                BlocProvider<WorkoutCubit>.value(value: workoutCubit),
                BlocProvider<ProfileCubit>.value(value: profileCubit),
              ],
              child: app,
            )
          : BlocProvider<WorkoutCubit>.value(value: workoutCubit, child: app),
    );
    await tester.pumpAndSettle();
  }

  group('WorkoutDetailScreen & WorkoutSetCard targets', () {
    testWidgets(
      'shows TARGETS button and active target summary for system workouts and navigates to WorkoutTargetsScreen',
      (tester) async {
        final workout = buildStrengthWorkout(
          createdBy: CreatedBy.system,
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final workoutCubit = _RecordingWorkoutCubit(workout);
        addTearDown(workoutCubit.close);

        await pumpWithRouter(tester, workoutCubit: workoutCubit);

        expect(find.text('80 kg × 10'), findsOneWidget);
        expect(find.text('TARGETS'), findsOneWidget);
        expect(find.text('EDIT'), findsNothing);
        expect(find.text('DELETE'), findsNothing);

        final targetsBtn = find.text('TARGETS');
        await tester.ensureVisible(targetsBtn);
        await tester.tap(targetsBtn);
        await tester.pumpAndSettle();

        expect(find.byType(WorkoutTargetsScreen), findsOneWidget);
      },
    );

    testWidgets('displays imperial units on WorkoutSetCard via ProfileCubit', (
      tester,
    ) async {
      final workout = buildStrengthWorkout(
        createdBy: CreatedBy.user,
        firstTargets: [
          WorkoutSetExerciseTargetDto(
            id: 501,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 5,
            targetWeight: Converters.lbsToGrams(135),
            effectiveFrom: 1700000000,
          ),
        ],
      );
      final workoutCubit = _RecordingWorkoutCubit(workout);
      final profileCubit = _StubProfileCubit(Units.imperial);
      addTearDown(workoutCubit.close);
      addTearDown(profileCubit.close);

      await pumpWithRouter(
        tester,
        workoutCubit: workoutCubit,
        profileCubit: profileCubit,
      );

      expect(find.text('135 lb × 5'), findsOneWidget);
      expect(find.text('TARGETS'), findsOneWidget);
    });

    testWidgets('hides TARGETS button for cardio workouts', (tester) async {
      const cardioWorkout = WorkoutDto(
        id: 1,
        name: 'Cardio Run',
        muscleGroups: {},
        muscles: emptyMuscles,
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 1,
        totalReps: 0,
        editorType: EditorType.cardio,
        createdBy: CreatedBy.system,
        cardioSets: [
          WorkoutCardioSetDto(
            id: 10,
            position: 1,
            setType: CardioSetType.constant,
            restSecs: 60,
            rounds: 1,
            exercises: [
              WorkoutCardioSetExerciseDto(
                id: 100,
                position: 1,
                exerciseId: 104,
                restSecs: 0,
                mode: CardioBaseMode.time,
                quantity: 1200,
                exercise: runningExercise,
              ),
            ],
          ),
        ],
      );
      final workoutCubit = _RecordingWorkoutCubit(cardioWorkout);
      addTearDown(workoutCubit.close);

      await pumpWithRouter(tester, workoutCubit: workoutCubit);

      expect(find.text('TARGETS'), findsNothing);
    });
  });

  group('WorkoutTargetsScreen', () {
    testWidgets(
      'diffs edits and removals on Save: upserts changed only, deletes removed, and pops',
      (tester) async {
        final workout = buildStrengthWorkout(
          createdBy: CreatedBy.system,
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
            WorkoutSetExerciseTargetDto(
              id: 502,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: 1,
              targetReps: 8,
              targetWeight: 90000,
              effectiveFrom: 1700000000,
            ),
            // Option exercise target should not be shown or deleted
            WorkoutSetExerciseTargetDto(
              id: 503,
              workoutSetExerciseId: 100,
              exerciseId: 102,
              setNumber: null,
              targetReps: 10,
              targetWeight: 60000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final workoutCubit = _RecordingWorkoutCubit(workout);
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1',
        );

        await tester.scrollUntilVisible(
          find.text('TARGETS'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('TARGETS'));
        await tester.pumpAndSettle();

        // Update default weight from 80 -> 85 kg
        final weightFields = find.widgetWithText(TextFormField, 'Weight');
        await tester.enterText(weightFields.first, '85');
        await tester.pumpAndSettle();

        // Remove Set 1 override (second delete button)
        final removeButtons = find.byTooltip('Remove target');
        await tester.ensureVisible(removeButtons.at(1));
        await tester.tap(removeButtons.at(1));
        await tester.pumpAndSettle();

        // Save
        final saveBtn = find.text('SAVE');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(workoutCubit.upsertCalls, 1);
        expect(workoutCubit.lastUpserts, [
          const WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 10,
            targetWeight: 85000,
            effectiveFrom: null,
          ),
          const WorkoutSetExerciseTargetUpsertInput.clear(
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: 1,
            effectiveFrom: null,
          ),
        ]);
        expect(workoutCubit.deleteCalls, 0);
        // Popped back to WorkoutDetailScreen
        expect(find.byType(WorkoutDetailScreen), findsOneWidget);
      },
    );

    testWidgets(
      'reconciles affected exercise scopes after History deletion while preserving unrelated unsaved drafts',
      (tester) async {
        final workout = buildStrengthWorkout(
          createdBy: CreatedBy.system,
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final historyEntries = const [
          WorkoutSetExerciseTargetDto(
            id: 501,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 10,
            targetWeight: 80000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetDto(
            id: 500,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 8,
            targetWeight: 70000,
            effectiveFrom: 1699000000,
          ),
        ];
        final workoutCubit = _RecordingWorkoutCubit(
          workout,
          historyEntries: historyEntries,
          onDeleteTarget: (targetId, current) {
            return current.copyWith(
              sets: Nullable([
                current.sets!.single.copyWith(
                  exercises: Nullable([
                    current.sets!.single.exercises!.first.copyWith(
                      targets: const Nullable([
                        WorkoutSetExerciseTargetDto(
                          id: 500,
                          workoutSetExerciseId: 100,
                          exerciseId: 101,
                          setNumber: null,
                          targetReps: 8,
                          targetWeight: 70000,
                          effectiveFrom: 1699000000,
                        ),
                      ]),
                    ),
                    current.sets!.single.exercises![1],
                  ]),
                ),
              ]),
            );
          },
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        // Add an unsaved target on exercise 2 (Dumbbell Fly) with weight 22.5 kg.
        expect(find.text('ADD TARGET'), findsOneWidget);
        await tester.ensureVisible(find.text('ADD TARGET'));
        await tester.tap(find.text('ADD TARGET'));
        await tester.pumpAndSettle();
        final weightFields = find.widgetWithText(TextFormField, 'Weight');
        await tester.enterText(weightFields.at(1), '22.5');
        await tester.pumpAndSettle();

        // Open History on exercise 1 (Bench Press) and delete the latest revision (501).
        await tester.ensureVisible(find.byTooltip('Target history').first);
        await tester.tap(find.byTooltip('Target history').first);
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Delete target').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        // Close History modal.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        // Exercise 1 reconciled to previous revision (70 kg), while exercise 2's unsaved 22.5 kg survived.
        expect(find.widgetWithText(TextFormField, '70'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, '22.5'), findsOneWidget);

        // Also delete the sole remaining revision (500) in History -> Exercise 1 transitions to empty state
        // while Exercise 2's unsaved 22.5 kg draft still survives.
        final emptyHistoryCubit = _RecordingWorkoutCubit(
          workout,
          historyEntries: const [
            WorkoutSetExerciseTargetDto(
              id: 500,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 8,
              targetWeight: 70000,
              effectiveFrom: 1699000000,
            ),
          ],
          onDeleteTarget: (targetId, current) {
            return current.copyWith(
              sets: Nullable([
                current.sets!.single.copyWith(
                  exercises: Nullable([
                    current.sets!.single.exercises!.first.copyWith(
                      targets: const Nullable(null),
                    ),
                    current.sets!.single.exercises![1],
                  ]),
                ),
              ]),
            );
          },
        );
        addTearDown(emptyHistoryCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: emptyHistoryCubit,
          initialLocation: '/workouts/1/targets',
        );
        await tester.ensureVisible(find.text('ADD TARGET'));
        await tester.tap(find.text('ADD TARGET'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Weight').at(1),
          '22.5',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byTooltip('Target history').first);
        await tester.tap(find.byTooltip('Target history').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Delete target').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        expect(find.text('ADD TARGET'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, '22.5'), findsOneWidget);
      },
    );

    testWidgets('no-op Save pops cleanly without calling mutations', (
      tester,
    ) async {
      final workout = buildStrengthWorkout(
        createdBy: CreatedBy.system,
        firstTargets: const [
          WorkoutSetExerciseTargetDto(
            id: 501,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 10,
            targetWeight: 80000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      final workoutCubit = _RecordingWorkoutCubit(workout);
      addTearDown(workoutCubit.close);

      await pumpWithRouter(
        tester,
        workoutCubit: workoutCubit,
        initialLocation: '/workouts/1',
      );

      await tester.ensureVisible(find.text('TARGETS'));
      await tester.tap(find.text('TARGETS'));
      await tester.pumpAndSettle();

      final saveBtn = find.text('SAVE');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(workoutCubit.upsertCalls, 0);
      expect(workoutCubit.deleteCalls, 0);
      expect(find.byType(WorkoutDetailScreen), findsOneWidget);
    });
  });

  group('WorkoutTargetHistoryModal', () {
    testWidgets(
      'loads history, paginates, deletes confirmed row, and clears history on close',
      (tester) async {
        final workout = buildStrengthWorkout(createdBy: CreatedBy.system);
        final historyEntries = List<WorkoutSetExerciseTargetDto>.generate(
          26,
          (index) => WorkoutSetExerciseTargetDto(
            id: 900 + index,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: index == 0 ? 1 : null,
            targetReps: 10,
            targetWeight: 70000 + index * 1000,
            effectiveFrom: 1700000000 - index * 86400,
          ),
        );
        final workoutCubit = _RecordingWorkoutCubit(
          workout,
          historyEntries: historyEntries,
          historyTotal: 26,
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        final historyButtons = find.byTooltip('Target history');
        await tester.tap(historyButtons.first);
        await tester.pumpAndSettle();

        expect(workoutCubit.historyCalls, 1);
        expect(find.text('Bench Press History'), findsOneWidget);
        expect(find.text('Set 1'), findsOneWidget);
        expect(find.text('70 kg × 10'), findsOneWidget);
        expect(find.text('Page 1 of 2'), findsOneWidget);

        // Paginate to page 2
        await tester.ensureVisible(find.text('NEXT'));
        await tester.tap(find.text('NEXT'));
        await tester.pumpAndSettle();

        expect(workoutCubit.lastHistoryOffset, kDefaultLimit);
        expect(find.text('Page 2 of 2'), findsOneWidget);
        expect(find.text('95 kg × 10'), findsOneWidget);

        // Delete row on page 2 -> returns to page 1 without reopening modal
        await tester.tap(find.byTooltip('Delete target'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        expect(workoutCubit.deletedTargetIds, [925]);
        expect(find.text('70 kg × 10'), findsOneWidget);
        expect(find.text('Page 1 of 1'), findsNothing);

        // Close modal -> clearTargetHistory called
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(workoutCubit.clearHistoryCalls, 1);
      },
    );

    testWidgets('renders Cleared label for cleared history entries', (
      tester,
    ) async {
      final workout = buildStrengthWorkout(createdBy: CreatedBy.system);
      final workoutCubit = _RecordingWorkoutCubit(
        workout,
        historyEntries: const [
          WorkoutSetExerciseTargetDto(
            id: 900,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: null,
            targetWeight: null,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      addTearDown(workoutCubit.close);

      await pumpWithRouter(
        tester,
        workoutCubit: workoutCubit,
        initialLocation: '/workouts/1/targets',
      );

      await tester.tap(find.byTooltip('Target history').first);
      await tester.pumpAndSettle();

      expect(find.text('Cleared'), findsOneWidget);
    });
  });

  group('Responsive & 200% text scaling', () {
    testWidgets(
      'WorkoutTargetsScreen and WorkoutSetCard render without overflow at 320px and 2.0x text scale',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevOnError);

        final workout = buildStrengthWorkout(
          createdBy: CreatedBy.system,
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
            WorkoutSetExerciseTargetDto(
              id: 502,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: 1,
              targetReps: 8,
              targetWeight: 90000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final workoutCubit = _RecordingWorkoutCubit(workout);
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1',
          surfaceSize: const Size(320, 640),
          textScale: 2.0,
        );
        await tester.scrollUntilVisible(
          find.byType(WorkoutSetCard),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(WorkoutSetCard), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('TARGETS'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('TARGETS'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkoutTargetsScreen), findsOneWidget);
        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'reloads fresh current targets on entry even when matching workout version is already cached',
      (tester) async {
        final staleCachedWorkout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 8,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final freshCurrentWorkout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 502,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 90000,
              effectiveFrom: 1700500000,
            ),
          ],
        );
        final completer = Completer<void>();
        final workoutCubit = _RecordingWorkoutCubit(
          staleCachedWorkout,
          refreshedWorkout: freshCurrentWorkout,
          getWorkoutCompleter: completer,
        );
        workoutCubit.emit(
          workoutCubit.state.copyWith(
            selectedWorkout: Nullable(staleCachedWorkout),
          ),
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        expect(workoutCubit.getWorkoutCalls, 1);
        expect(workoutCubit.lastRefresh, isTrue);
        expect(workoutCubit.lastTargetsAsOf, isNull);
        expect(find.text('80'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNull,
        );

        completer.complete();
        await tester.pumpAndSettle();

        expect(find.text('90'), findsOneWidget);
        expect(find.text('10'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNotNull,
        );
      },
    );

    testWidgets(
      'direct route without pop rebases initial targets after save so a subsequent removal clears',
      (tester) async {
        final workout = buildStrengthWorkout();
        final workoutCubit = _RecordingWorkoutCubit(
          workout,
          updateSelectedOnUpsert: true,
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        await tester.tap(find.text('ADD TARGET').first);
        await tester.pumpAndSettle();

        final firstExerciseCard = find.byType(ExerciseTargetsInput).first;
        await tester.enterText(
          find.descendant(
            of: firstExerciseCard,
            matching: find.widgetWithText(TextFormField, 'Weight'),
          ),
          '75',
        );
        await tester.pumpAndSettle();

        final saveBtn = find.text('SAVE');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(workoutCubit.upsertCalls, 1);
        expect(workoutCubit.lastUpserts, [
          const WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 8,
            targetWeight: 75000,
            effectiveFrom: null,
          ),
        ]);

        // Stayed on the route (canPop == false); removing the saved target and
        // saving again must emit a clear rather than computing an empty diff.
        await tester.tap(
          find.descendant(
            of: find.byType(ExerciseTargetsInput).first,
            matching: find.byTooltip('Remove target'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(workoutCubit.upsertCalls, 2);
        expect(workoutCubit.lastUpserts, [
          const WorkoutSetExerciseTargetUpsertInput.clear(
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            effectiveFrom: null,
          ),
        ]);
      },
    );
  });

  group('Copilot review regression tests', () {
    testWidgets(
      'WorkoutTargetHistoryModal disables closing while deletion is pending and WorkoutTargetsScreen reconciles when done',
      (tester) async {
        final workout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final deleteCompleter = Completer<void>();
        final workoutCubit = _RecordingWorkoutCubit(
          workout,
          deleteCompleter: deleteCompleter,
          historyEntries: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
          onDeleteTarget: (_, current) =>
              buildStrengthWorkout(firstTargets: const []),
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        await tester.tap(find.byIcon(Icons.history).first);
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Delete target'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // While deletion is pending, modal cannot be dismissed.
        final modal = tester.widget<AppModal>(find.byType(AppModal));
        expect(modal.canClose, isFalse);
        final popScope = tester.widget<PopScope>(find.byType(PopScope));
        expect(popScope.canPop, isFalse);

        // Complete deletion -> modal becomes closable and closing reconciles target out.
        deleteCompleter.complete();
        await tester.pumpAndSettle();

        expect(tester.widget<AppModal>(find.byType(AppModal)).canClose, isTrue);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        expect(find.text('80'), findsNothing);
      },
    );

    testWidgets(
      'direct route retains drafts on post-save refresh failure and reconciles via Retry sync',
      (tester) async {
        final initialWorkout = buildStrengthWorkout();
        final syncedWorkout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 601,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 8,
              targetWeight: 75000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final workoutCubit = _RecordingWorkoutCubit(
          initialWorkout,
          refreshedWorkout: syncedWorkout,
          simulateRefreshFailureOnUpsert: true,
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        await tester.tap(find.text('ADD TARGET').first);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byType(ExerciseTargetsInput).first,
            matching: find.widgetWithText(TextFormField, 'Weight'),
          ),
          '75',
        );
        await tester.pumpAndSettle();

        final saveBtn = find.text('SAVE');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        // Draft target 75 is preserved, Retry sync callout is shown, Save is disabled.
        expect(find.text('75'), findsOneWidget);
        expect(find.text('RETRY SYNC'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNull,
        );

        // Tap RETRY SYNC -> refreshes from syncedWorkout and clears warning.
        await tester.tap(find.text('RETRY SYNC'));
        await tester.pumpAndSettle();

        expect(find.text('RETRY SYNC'), findsNothing);
        expect(find.text('75'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNotNull,
        );
      },
    );

    testWidgets(
      'WorkoutTargetHistoryModal shows error with Retry on initial and Next page failures instead of empty/stale rows',
      (tester) async {
        final entries = List.generate(
          30,
          (i) => WorkoutSetExerciseTargetDto(
            id: 700 + i,
            workoutSetExerciseId: 100,
            exerciseId: 101,
            setNumber: null,
            targetReps: 10,
            targetWeight: 50000 + i * 1000,
            effectiveFrom: 1700000000 + i * 1000,
          ),
        );
        final workout = buildStrengthWorkout();
        final workoutCubit = _RecordingWorkoutCubit(
          workout,
          historyEntries: entries,
          failHistoryOffsets: {0, 25},
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        await tester.tap(find.byIcon(Icons.history).first);
        await tester.pumpAndSettle();

        // Initial load failure -> shows AppErrorState with RETRY, not 'No target history yet'.
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('No target history yet'), findsNothing);
        expect(find.text('RETRY'), findsOneWidget);

        // Retry initial load -> Page 1 renders.
        await tester.tap(find.text('RETRY'));
        await tester.pumpAndSettle();
        expect(find.text('Page 1 of 2'), findsOneWidget);
        expect(find.text('50 kg × 10'), findsOneWidget);

        // Tap Next -> offset 25 fails -> shows error with Retry instead of Page 1 rows.
        final nextBtn = find.text('NEXT');
        await tester.ensureVisible(nextBtn);
        await tester.tap(nextBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('50 kg × 10'), findsNothing);
        expect(find.text('RETRY'), findsOneWidget);

        // Retry Next -> reloads offset 25 and renders Page 2.
        await tester.tap(find.text('RETRY'));
        await tester.pumpAndSettle();
        expect(workoutCubit.lastHistoryOffset, 25);
        expect(find.text('Page 2 of 2'), findsOneWidget);
        expect(find.text('75 kg × 10'), findsOneWidget);
      },
    );

    testWidgets(
      'WorkoutTargetsScreen blocks editing/Save on cached entry refresh failure and recovers on Retry sync',
      (tester) async {
        final staleCachedWorkout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 501,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 8,
              targetWeight: 80000,
              effectiveFrom: 1700000000,
            ),
          ],
        );
        final freshWorkout = buildStrengthWorkout(
          firstTargets: const [
            WorkoutSetExerciseTargetDto(
              id: 502,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              setNumber: null,
              targetReps: 10,
              targetWeight: 95000,
              effectiveFrom: 1700500000,
            ),
          ],
        );
        final workoutCubit = _RecordingWorkoutCubit(
          staleCachedWorkout,
          refreshedWorkout: freshWorkout,
          simulateGetWorkoutError: true,
        );
        workoutCubit.emit(
          workoutCubit.state.copyWith(
            selectedWorkout: Nullable(staleCachedWorkout),
          ),
        );
        addTearDown(workoutCubit.close);

        await pumpWithRouter(
          tester,
          workoutCubit: workoutCubit,
          initialLocation: '/workouts/1/targets',
        );

        // Entry refresh failed while cached workout was present: Save is disabled
        // and RETRY SYNC callout is displayed.
        expect(find.text('RETRY SYNC'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNull,
        );
        expect(
          tester
              .widget<ExerciseTargetsInput>(
                find.byType(ExerciseTargetsInput).first,
              )
              .isLoading,
          isTrue,
        );

        // Tap RETRY SYNC -> succeeds, hydrates 95 kg, clears callout, enables Save.
        await tester.tap(find.text('RETRY SYNC'));
        await tester.pumpAndSettle();

        expect(find.text('RETRY SYNC'), findsNothing);
        expect(find.text('95'), findsOneWidget);
        expect(find.text('10'), findsOneWidget);
        expect(
          tester.widget<AppSaveButtons>(find.byType(AppSaveButtons)).onSave,
          isNotNull,
        );
        expect(
          tester
              .widget<ExerciseTargetsInput>(
                find.byType(ExerciseTargetsInput).first,
              )
              .isLoading,
          isFalse,
        );
      },
    );
  });
}
