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
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/active_workout_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_history_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_target_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_targets_input.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_exercise_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_set_exercise_log.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/history/detail/workout_record_set_group.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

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

class _StubActiveWorkoutCubit extends ActiveWorkoutCubit {
  _StubActiveWorkoutCubit({
    required WorkoutDto workout,
    WorkoutRecordDto? workoutRecord,
    int currentSetNumber = 1,
  }) : super(
         workoutRepository: WorkoutRepository.create(),
         workoutRecordRepository: WorkoutRecordRepository.create(),
         workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
       ) {
    emit(
      state.copyWith(
        workout: Nullable(workout),
        workoutRecord: workoutRecord != null ? Nullable(workoutRecord) : null,
        currentSetNumber: currentSetNumber,
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> startWorkout(
    int workoutId, {
    int? workoutPlanRecordId,
    int? week,
    int? day,
    int? workoutPosition,
  }) async {}
}

class _RecordingHistoryWorkoutCubit extends WorkoutCubit {
  _RecordingHistoryWorkoutCubit(this._workout)
    : super(workoutRepository: WorkoutRepository.create());

  final WorkoutDto _workout;
  final List<int?> requestedTargetsAsOf = [];
  Completer<WorkoutDto>? delayedGetWorkoutCompleter;
  ErrorState? nextGetWorkoutError;
  int nextRequestId = 1;

  @override
  Future<void> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
  }) async {
    final requestId = state.selectedWorkoutRequestId + 1;
    emit(state.copyWith(selectedWorkoutRequestId: requestId));
    requestedTargetsAsOf.add(targetsAsOf);
    if (delayedGetWorkoutCompleter != null) {
      final completer = delayedGetWorkoutCompleter!;
      delayedGetWorkoutCompleter = null;
      final loaded = await completer.future;
      if (isClosed || requestId != state.selectedWorkoutRequestId) return;
      if (nextGetWorkoutError != null) {
        final err = nextGetWorkoutError!;
        nextGetWorkoutError = null;
        emit(state.copyWith(error: Nullable(err), isLoading: false));
        return;
      }
      emit(
        state.copyWith(
          selectedWorkout: Nullable(loaded),
          isLoading: false,
          error: const Nullable(null),
        ),
      );
      return;
    }
    if (nextGetWorkoutError != null) {
      final err = nextGetWorkoutError!;
      nextGetWorkoutError = null;
      emit(state.copyWith(error: Nullable(err), isLoading: false));
      return;
    }
    emit(
      state.copyWith(
        selectedWorkout: Nullable(_workout),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }
}

class _StubWorkoutRecordCubit extends WorkoutRecordCubit {
  _StubWorkoutRecordCubit(this._record, {this.delayedCompleter})
    : super(workoutRecordRepository: WorkoutRecordRepository.create());

  final WorkoutRecordDto _record;
  final Completer<WorkoutRecordDto>? delayedCompleter;

  @override
  Future<void> getWorkoutRecord(int id) async {
    final loaded = delayedCompleter != null
        ? await delayedCompleter!.future
        : _record;
    if (isClosed) return;
    emit(
      state.copyWith(selectedWorkoutRecord: Nullable(loaded), isLoading: false),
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
  const assistedDip = ExerciseDto(
    id: 102,
    name: 'Assisted Dip',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.negative,
    ),
    createdBy: CreatedBy.system,
  );
  const inclinePress = ExerciseDto(
    id: 103,
    name: 'Incline Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );

  group('ActiveExerciseCard target badge', () {
    testWidgets(
      'renders Target badge when targetText is provided and omits when null',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  ActiveExerciseCard(
                    minSets: 3,
                    maxSets: null,
                    currentSet: 1,
                    exercises: 1,
                    currentExercise: 1,
                    minReps: 8,
                    maxReps: 10,
                    toMaxReps: false,
                    exerciseName: 'Bench Press',
                    recommendedRestSecs: 90,
                    maxRestSecs: null,
                    difficulty: null,
                    targetText: '80 kg × 10',
                  ),
                  ActiveExerciseCard(
                    minSets: 3,
                    maxSets: null,
                    currentSet: 1,
                    exercises: 1,
                    currentExercise: 1,
                    minReps: 8,
                    maxReps: 10,
                    toMaxReps: false,
                    exerciseName: 'Incline Press',
                    recommendedRestSecs: 90,
                    maxRestSecs: null,
                    difficulty: null,
                    targetText: null,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
        expect(find.byIcon(Icons.track_changes), findsOneWidget);
      },
    );
  });

  group('ActiveWorkoutScreen target display and prefill', () {
    testWidgets(
      'displays active target badge and prefills Set 1 from target and Set 2 from per-set override',
      (tester) async {
        final workout = WorkoutDto(
          id: 1,
          name: 'Push Day',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 3,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 30,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                    WorkoutSetExerciseTargetDto(
                      id: 2,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: 2,
                      targetReps: 6,
                      targetWeight: 95000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final activeCubit = _StubActiveWorkoutCubit(
          workout: workout,
          currentSetNumber: 1,
        );
        final profileCubit = _StubProfileCubit(Units.metric);
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(home: ActiveWorkoutScreen(workoutId: 1)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
        final set1Log = tester.widget<ActiveSetExerciseLog>(
          find.byType(ActiveSetExerciseLog),
        );
        expect(set1Log.initialWeight, 80.0);
        expect(set1Log.initialReps, 10);

        // Advance to Set 2 with a logged Set 1 (85kg x 10): Set 2 override (95kg x 6) wins
        final set1Record = WorkoutSetRecordDto(
          id: 50,
          workoutSetId: 10,
          setNumber: 1,
          startedAt: DateTime.utc(2026, 1, 1),
          setExerciseRecords: const [
            WorkoutSetExerciseRecordDto(
              id: 500,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              reps: 10,
              weightGrams: 85000,
              difficulty: WorkoutSetExerciseDifficulty(
                value: 2,
                type: WorkoutSetExerciseDifficultyType.rir,
              ),
            ),
          ],
        );
        activeCubit.emit(
          activeCubit.state.copyWith(
            currentSetNumber: 2,
            workoutRecord: Nullable(
              WorkoutRecordDto(
                id: 1,
                workoutId: 1,
                currentSetPosition: 0,
                currentSetNumber: 2,
                currentExercisePosition: 0,
                totalSets: 1,
                totalReps: 10,
                totalRestSecs: 0,
                totalVolume: 85000 * 10,
                muscles: emptyMuscles,
                startedAt: DateTime.utc(2026, 1, 1),
                setRecords: [set1Record],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Target: 95 kg × 6'), findsOneWidget);
        final set2Log = tester.widget<ActiveSetExerciseLog>(
          find.byType(ActiveSetExerciseLog),
        );
        expect(set2Log.initialWeight, 95.0);
        expect(set2Log.initialReps, 6);
      },
    );
  });

  group('WorkoutHistoryDetailScreen & WorkoutRecordSetGroup targets', () {
    testWidgets(
      'syncs historical targetsAsOf and renders hit vs below status for positive, negative, and option exercises',
      (tester) async {
        final startedAt = DateTime.utc(2026, 3, 1, 10, 30);
        final workout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.superSet,
              minSets: 2,
              recommendedRestSecs: 90,
              totalExercises: 2,
              totalReps: 20,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  options: [
                    WorkoutSetExerciseOptionDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 103,
                      position: 1,
                      exercise: inclinePress,
                    ),
                  ],
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
                WorkoutSetExerciseDto(
                  id: 101,
                  position: 2,
                  exerciseId: 102,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: assistedDip,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 2,
                      workoutSetExerciseId: 101,
                      exerciseId: 102,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 20000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final record = WorkoutRecordDto(
          id: 77,
          workoutId: 1,
          currentSetPosition: 0,
          currentSetNumber: 2,
          currentExercisePosition: 0,
          totalSets: 2,
          totalReps: 28,
          totalRestSecs: 90,
          totalVolume: 1290000,
          muscles: emptyMuscles,
          startedAt: startedAt,
          completedAt: startedAt.add(const Duration(minutes: 45)),
          setRecords: [
            WorkoutSetRecordDto(
              id: 50,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: startedAt.add(const Duration(minutes: 2)),
              setExerciseRecords: const [
                // Set 1: Option exercise (Incline Press) hits reps-only fallback (10 >= 10)
                WorkoutSetExerciseRecordDto(
                  id: 500,
                  workoutSetExerciseId: 100,
                  exerciseId: 103,
                  reps: 10,
                  weightGrams: 50000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: inclinePress,
                ),
                // Set 1: Assisted Dip (negative progress): 15kg <= 20kg & 10 >= 10 -> HIT
                WorkoutSetExerciseRecordDto(
                  id: 501,
                  workoutSetExerciseId: 101,
                  exerciseId: 102,
                  reps: 10,
                  weightGrams: 15000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: assistedDip,
                ),
              ],
            ),
            WorkoutSetRecordDto(
              id: 51,
              workoutSetId: 10,
              setNumber: 2,
              startedAt: startedAt.add(const Duration(minutes: 3)),
              completedAt: startedAt.add(const Duration(minutes: 5)),
              setExerciseRecords: const [
                // Set 2: Bench Press 80kg x 8 (< 10 reps) -> BELOW target
                WorkoutSetExerciseRecordDto(
                  id: 502,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 8,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 1,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
          ],
        );

        final workoutCubit = _RecordingHistoryWorkoutCubit(workout);
        final recordCubit = _StubWorkoutRecordCubit(record);
        final profileCubit = _StubProfileCubit(Units.metric);
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(
              home: WorkoutHistoryDetailScreen(
                workoutId: 1,
                workoutRecordId: 77,
                version: 1,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          workoutCubit.requestedTargetsAsOf,
          contains(DateUtilities.getDateUnix(startedAt)),
        );
        await tester.scrollUntilVisible(
          find.text('Target: 10 reps'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 10 reps'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Target: 20 kg × 10'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 20 kg × 10'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Target: 80 kg × 10'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
        // 2 hits (option reps-only + assisted dip), 1 below (bench press 8 < 10)
        expect(find.byIcon(Icons.check_circle_outline), findsNWidgets(2));
        expect(find.byIcon(Icons.track_changes), findsOneWidget);
      },
    );

    testWidgets(
      'cold open waits for record, issues one dated read, and cancels pending read on dispose',
      (tester) async {
        final startedAt = DateTime.utc(2026, 3, 1, 10, 30);
        final historicalWorkout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 2,
          totalReps: 20,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 1,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 10,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final record = WorkoutRecordDto(
          id: 77,
          workoutId: 1,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          totalSets: 1,
          totalReps: 10,
          totalRestSecs: 0,
          totalVolume: 80000 * 10,
          muscles: emptyMuscles,
          startedAt: startedAt,
          completedAt: startedAt.add(const Duration(minutes: 20)),
          setRecords: [
            WorkoutSetRecordDto(
              id: 50,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: startedAt.add(const Duration(minutes: 2)),
              setExerciseRecords: const [
                WorkoutSetExerciseRecordDto(
                  id: 500,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 10,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
          ],
        );

        final recordCompleter = Completer<WorkoutRecordDto>();
        final workoutCompleter = Completer<WorkoutDto>();
        final workoutCubit = _RecordingHistoryWorkoutCubit(historicalWorkout)
          ..delayedGetWorkoutCompleter = workoutCompleter;
        final recordCubit = _StubWorkoutRecordCubit(
          record,
          delayedCompleter: recordCompleter,
        );
        final profileCubit = _StubProfileCubit(Units.metric);
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(
              home: WorkoutHistoryDetailScreen(
                workoutId: 1,
                workoutRecordId: 77,
                version: 1,
              ),
            ),
          ),
        );
        await tester.pump();

        // While record is pending, no undated getWorkout call is issued.
        expect(workoutCubit.requestedTargetsAsOf, isEmpty);

        // Complete record -> issues exactly one dated getWorkout(targetsAsOf: startedAt).
        recordCompleter.complete(record);
        await tester.pump();
        expect(workoutCubit.requestedTargetsAsOf, [
          DateUtilities.getDateUnix(startedAt),
        ]);

        // Complete historical workout -> displays historical target hit (80 kg x 10).
        workoutCompleter.complete(historicalWorkout);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Target: 80 kg × 10'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

        // Navigating away while a dated read is pending cancels it so it cannot overwrite state.
        final pendingWorkoutCompleter = Completer<WorkoutDto>();
        final workoutCubit2 = _RecordingHistoryWorkoutCubit(historicalWorkout)
          ..delayedGetWorkoutCompleter = pendingWorkoutCompleter;
        final recordCubit2 = _StubWorkoutRecordCubit(record);
        addTearDown(workoutCubit2.close);
        addTearDown(recordCubit2.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit2),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit2),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(
              home: WorkoutHistoryDetailScreen(
                workoutId: 1,
                workoutRecordId: 77,
                version: 1,
              ),
            ),
          ),
        );
        await tester.pump();

        // Unmount screen before pending historical read completes.
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        pendingWorkoutCompleter.complete(historicalWorkout);
        await tester.pumpAndSettle();
        expect(workoutCubit2.state.selectedWorkout, isNull);
      },
    );
  });

  group('Weight precision consistency across entry, prefill, and history', () {
    testWidgets(
      'preserves 20.1 kg (20100g) and imperial 44.3 lb (20094g) through entry, ActiveSetExerciseLog prefill, and hit status',
      (tester) async {
        for (final testCase in [
          (units: Units.metric, inputText: '20.1', expectedGrams: 20100),
          (
            units: Units.imperial,
            inputText: '44.3',
            expectedGrams: Converters.lbsToGrams(44.3),
          ),
        ]) {
          List<ExerciseTargetEditorData> edited = [
            ExerciseTargetEditorData(
              setNumber: null,
              targetReps: 10,
              targetWeight: 0,
            ),
          ];

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    return ExerciseTargetsInput(
                      targets: edited,
                      maxAllowedSets: 3,
                      minReps: 8,
                      toMaxReps: false,
                      units: testCase.units,
                      isLoading: false,
                      initiallyExpanded: true,
                      onChanged: (next) => setState(() => edited = next),
                    );
                  },
                ),
              ),
            ),
          );

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Weight'),
            testCase.inputText,
          );
          await tester.pumpAndSettle();
          expect(edited.single.targetWeight, testCase.expectedGrams);

          int? loggedGrams;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ActiveSetExerciseLog(
                  units: testCase.units,
                  initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
                  initialDifficultyValue: 2,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  setNumber: 1,
                  initialWeightGrams: edited.single.targetWeight,
                  initialReps: 10,
                  isLoading: false,
                  isOptional: false,
                  onSkip: () {},
                  onLogSet:
                      ({
                        required weightGrams,
                        required reps,
                        required difficulty,
                      }) {
                        loggedGrams = weightGrams;
                      },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.widgetWithText(TextFormField, testCase.inputText),
            findsOneWidget,
          );

          await tester.tap(find.text('LOG SET'));
          await tester.pumpAndSettle();
          expect(loggedGrams, testCase.expectedGrams);

          final target = (
            targetReps: 10,
            targetWeight: testCase.expectedGrams,
            effectiveFrom: 1700000000,
            isSetOverride: false,
          );
          expect(
            isTargetMet(
              target: target,
              actualWeightGrams: loggedGrams!,
              actualReps: 10,
              weightProgress: ExerciseWeightProgress.positive,
            ),
            isTrue,
          );

          // Render WorkoutRecordSetGroup with the logged integer grams and verify hit icon.
          final groupSet = WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 10,
            exercises: [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                exerciseId: 101,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
                exercise: benchPress,
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 1,
                    workoutSetExerciseId: 100,
                    exerciseId: 101,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: testCase.expectedGrams,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          );
          final groupRecord = WorkoutSetRecordDto(
            id: 50,
            workoutSetId: 10,
            setNumber: 1,
            startedAt: DateTime.utc(2026, 3, 1, 10),
            completedAt: DateTime.utc(2026, 3, 1, 10, 2),
            setExerciseRecords: [
              WorkoutSetExerciseRecordDto(
                id: 500,
                workoutSetExerciseId: 100,
                exerciseId: 101,
                reps: 10,
                weightGrams: loggedGrams!,
                difficulty: const WorkoutSetExerciseDifficulty(
                  value: 2,
                  type: WorkoutSetExerciseDifficultyType.rir,
                ),
                exercise: benchPress,
              ),
            ],
          );
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: WorkoutRecordSetGroup(
                  units: testCase.units,
                  initiallyExpanded: true,
                  workoutSet: groupSet,
                  setRecords: [groupRecord],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
        }
      },
    );
  });

  group('Responsive & 200% text scaling', () {
    testWidgets(
      'ActiveExerciseCard and WorkoutRecordSetGroup render without overflow at 320px and 2.0x text scale',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevOnError);

        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final workoutSet = WorkoutSetDto(
          id: 10,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
          exercises: const [
            WorkoutSetExerciseDto(
              id: 100,
              position: 1,
              exerciseId: 101,
              minReps: 8,
              maxReps: 10,
              toMaxReps: false,
              exercise: benchPress,
              targets: [
                WorkoutSetExerciseTargetDto(
                  id: 1,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  setNumber: null,
                  targetReps: 10,
                  targetWeight: 80000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        );
        final setRecord = WorkoutSetRecordDto(
          id: 50,
          workoutSetId: 10,
          setNumber: 1,
          startedAt: DateTime.utc(2026, 3, 1, 10),
          completedAt: DateTime.utc(2026, 3, 1, 10, 2),
          setExerciseRecords: const [
            WorkoutSetExerciseRecordDto(
              id: 500,
              workoutSetExerciseId: 100,
              exerciseId: 101,
              reps: 10,
              weightGrams: 80000,
              difficulty: WorkoutSetExerciseDifficulty(
                value: 2,
                type: WorkoutSetExerciseDifficultyType.rir,
              ),
              exercise: benchPress,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      const ActiveExerciseCard(
                        minSets: 3,
                        maxSets: null,
                        currentSet: 1,
                        exercises: 1,
                        currentExercise: 1,
                        minReps: 8,
                        maxReps: 10,
                        toMaxReps: false,
                        exerciseName: 'Bench Press',
                        recommendedRestSecs: 90,
                        maxRestSecs: null,
                        difficulty: null,
                        targetText: '80 kg × 10',
                      ),
                      WorkoutRecordSetGroup(
                        units: Units.metric,
                        initiallyExpanded: true,
                        workoutSet: workoutSet,
                        setRecords: [setRecord],
                      ),
                      ActiveSetExerciseLog(
                        units: Units.metric,
                        initialDifficultyType:
                            WorkoutSetExerciseDifficultyType.rir,
                        initialDifficultyValue: 2,
                        workoutSetExerciseId: 100,
                        exerciseId: 101,
                        setNumber: 1,
                        initialWeightGrams: 20100,
                        initialReps: 10,
                        isLoading: false,
                        isOptional: false,
                        onSkip: () {},
                        onLogSet: ({
                          required weightGrams,
                          required reps,
                          required difficulty,
                        }) {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        FlutterError.onError = prevOnError;
        expect(errors, isEmpty);
      },
    );
  });

  group('Copilot review regression tests', () {
    testWidgets(
      'WorkoutHistoryDetailScreen hides target comparisons while dated read is pending or failed and retries on tap',
      (tester) async {
        final startedAt = DateTime.utc(2026, 3, 1, 10, 30);
        final cachedUndatedWorkout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 1,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 10,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 2,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 12,
                      targetWeight: 100000,
                      effectiveFrom: 1780000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final historicalWorkout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 1,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 10,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final record = WorkoutRecordDto(
          id: 77,
          workoutId: 1,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          totalSets: 1,
          totalReps: 10,
          totalRestSecs: 0,
          totalVolume: 80000 * 10,
          muscles: emptyMuscles,
          startedAt: startedAt,
          completedAt: startedAt.add(const Duration(minutes: 20)),
          setRecords: [
            WorkoutSetRecordDto(
              id: 50,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: startedAt.add(const Duration(minutes: 2)),
              setExerciseRecords: const [
                WorkoutSetExerciseRecordDto(
                  id: 500,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 10,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
          ],
        );

        final completer = Completer<WorkoutDto>();
        final workoutCubit = _RecordingHistoryWorkoutCubit(historicalWorkout)
          ..delayedGetWorkoutCompleter = completer
          ..nextGetWorkoutError = const ErrorState(
            type: 'operationFailure',
            description: 'Historical read failed',
          );
        workoutCubit.emit(
          workoutCubit.state.copyWith(
            selectedWorkout: Nullable(cachedUndatedWorkout),
          ),
        );
        final recordCubit = _StubWorkoutRecordCubit(record);
        final profileCubit = _StubProfileCubit(Units.metric);
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(
              home: WorkoutHistoryDetailScreen(
                workoutId: 1,
                workoutRecordId: 77,
                version: 1,
              ),
            ),
          ),
        );
        await tester.pump();

        // Scroll record sets into view so negative target assertions are non-vacuous.
        await tester.scrollUntilVisible(
          find.byType(WorkoutRecordSetGroup),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        // While dated read is pending, cached 100 kg target is NOT rendered.
        expect(find.textContaining('Target:'), findsNothing);

        // Complete with error -> still hides cached target and shows Retry callout.
        completer.complete(historicalWorkout);
        await tester.pumpAndSettle();

        expect(find.textContaining('Target:'), findsNothing);
        await tester.scrollUntilVisible(
          find.byType(AppCallout),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(AppCallout), findsOneWidget);
        expect(find.text('Historical read failed'), findsOneWidget);
        expect(find.text('RETRY'), findsOneWidget);

        // Tap Retry -> succeeds and renders historical 80 kg target hit.
        await tester.tap(find.text('RETRY'));
        await tester.pumpAndSettle();

        expect(workoutCubit.requestedTargetsAsOf, hasLength(2));
        expect(find.byType(AppCallout), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Target: 80 kg × 10'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      },
    );

    testWidgets(
      'WorkoutRecordSetGroup exposes semantic labels on target met and below-target icons',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final workoutSet = WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 20,
            exercises: const [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                exerciseId: 101,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
                exercise: benchPress,
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 1,
                    workoutSetExerciseId: 100,
                    exerciseId: 101,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          );
          final setRecords = [
            WorkoutSetRecordDto(
              id: 50,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: DateTime.utc(2026, 3, 1, 10),
              completedAt: DateTime.utc(2026, 3, 1, 10, 2),
              setExerciseRecords: const [
                WorkoutSetExerciseRecordDto(
                  id: 500,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 10,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
            WorkoutSetRecordDto(
              id: 51,
              workoutSetId: 10,
              setNumber: 2,
              startedAt: DateTime.utc(2026, 3, 1, 10, 3),
              completedAt: DateTime.utc(2026, 3, 1, 10, 5),
              setExerciseRecords: const [
                WorkoutSetExerciseRecordDto(
                  id: 501,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 8,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 1,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
          ];

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: WorkoutRecordSetGroup(
                  units: Units.metric,
                  initiallyExpanded: true,
                  workoutSet: workoutSet,
                  setRecords: setRecords,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.bySemanticsLabel(RegExp('Target met')), findsOneWidget);
          expect(find.bySemanticsLabel(RegExp('Below target')), findsOneWidget);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'WorkoutHistoryDetailScreen does not mark historical targets hydrated when dated read is superseded by a newer request',
      (tester) async {
        final startedAt = DateTime.utc(2026, 3, 1, 10, 30);
        final newerUndatedWorkout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 1,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 10,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 2,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 12,
                      targetWeight: 100000,
                      effectiveFrom: 1780000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final historicalWorkout = WorkoutDto(
          id: 1,
          name: 'Upper Body',
          muscleGroups: const {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 1,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 10,
              exercises: const [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  exerciseId: 101,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  exercise: benchPress,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 101,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final record = WorkoutRecordDto(
          id: 77,
          workoutId: 1,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          totalSets: 1,
          totalReps: 10,
          totalRestSecs: 0,
          totalVolume: 80000 * 10,
          muscles: emptyMuscles,
          startedAt: startedAt,
          completedAt: startedAt.add(const Duration(minutes: 20)),
          setRecords: [
            WorkoutSetRecordDto(
              id: 50,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: startedAt.add(const Duration(minutes: 2)),
              setExerciseRecords: const [
                WorkoutSetExerciseRecordDto(
                  id: 500,
                  workoutSetExerciseId: 100,
                  exerciseId: 101,
                  reps: 10,
                  weightGrams: 80000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 2,
                    type: WorkoutSetExerciseDifficultyType.rir,
                  ),
                  exercise: benchPress,
                ),
              ],
            ),
          ],
        );

        final completer = Completer<WorkoutDto>();
        final workoutCubit = _RecordingHistoryWorkoutCubit(historicalWorkout)
          ..delayedGetWorkoutCompleter = completer;
        final recordCubit = _StubWorkoutRecordCubit(record);
        final profileCubit = _StubProfileCubit(Units.metric);
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(
              home: WorkoutHistoryDetailScreen(
                workoutId: 1,
                workoutRecordId: 77,
                version: 1,
              ),
            ),
          ),
        );
        await tester.pump();

        // While the dated read is in-flight, a newer undated read completes with
        // the same workout ID/version and error == null, superseding requestId.
        workoutCubit.emit(
          workoutCubit.state.copyWith(
            selectedWorkout: Nullable(newerUndatedWorkout),
            selectedWorkoutRequestId:
                workoutCubit.state.selectedWorkoutRequestId + 1,
            isLoading: false,
            error: const Nullable(null),
          ),
        );
        await tester.pump();

        // Complete the superseded dated read; scroll into view and assert hidden.
        completer.complete(historicalWorkout);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byType(WorkoutRecordSetGroup),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Target:'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('RETRY'),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('RETRY'), findsOneWidget);

        // Tapping Retry issues a fresh dated read and hydrates historical comparisons.
        await tester.tap(find.text('RETRY'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Target: 80 kg × 10'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Target: 80 kg × 10'), findsOneWidget);
      },
    );
  });
}
