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
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_set_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _RecordingWorkoutCubit extends WorkoutCubit {
  _RecordingWorkoutCubit(
    WorkoutDto workout, {
    List<WorkoutSetExerciseTargetDto> historyEntries = const [],
    int? historyTotal,
  }) : _workout = workout,
       _historyEntries = historyEntries,
       _historyTotal = historyTotal ?? historyEntries.length,
       super(workoutRepository: WorkoutRepository.create());

  final WorkoutDto _workout;
  final List<WorkoutSetExerciseTargetDto> _historyEntries;
  final int _historyTotal;

  List<WorkoutSetExerciseTargetUpsertInput>? lastUpserts;
  final List<int> deletedTargetIds = [];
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
    emit(state.copyWith(selectedWorkout: Nullable(_workout), isLoading: false));
  }

  @override
  Future<bool> upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) async {
    upsertCalls++;
    lastUpserts = targets;
    return true;
  }

  @override
  Future<bool> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) async {
    deleteCalls++;
    deletedTargetIds.add(targetId);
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
    final pageItems = _historyEntries.skip(offset).take(limit).toList();
    emit(
      state.copyWith(
        targetHistoryQuery: Nullable(
          WorkoutTargetHistoryQuery(
            workoutSetExerciseId: workoutSetExerciseId,
            exerciseId: exerciseId,
            filterBySetNumber: setNumber != null,
            setNumber: setNumber?.value,
            limit: limit,
            offset: offset,
            total: _historyTotal,
          ),
        ),
        targetHistory: pageItems,
        isLoadingTargetHistory: false,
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

        await tester.ensureVisible(find.text('TARGETS'));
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
        ]);
        expect(workoutCubit.deleteCalls, 1);
        expect(workoutCubit.deletedTargetIds, [502]);
        // Popped back to WorkoutDetailScreen
        expect(find.byType(WorkoutDetailScreen), findsOneWidget);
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

        // Delete row on page 2
        await tester.tap(find.byTooltip('Delete target'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        expect(workoutCubit.deletedTargetIds, [925]);

        // Close modal -> clearTargetHistory called
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(workoutCubit.clearHistoryCalls, 1);
      },
    );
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
        expect(find.byType(WorkoutSetCard), findsOneWidget);

        await tester.ensureVisible(find.text('TARGETS'));
        await tester.tap(find.text('TARGETS'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkoutTargetsScreen), findsOneWidget);
        expect(errors, isEmpty);
      },
    );
  });
}
