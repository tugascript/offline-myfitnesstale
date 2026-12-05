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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_detail_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_records_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_metrics_label.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/cardio_exercise_record_form.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/create_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/edit_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/update_exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';

import '../../support/test_database.dart';

class _TestProfileCubit extends ProfileCubit {
  _TestProfileCubit() : super(profileRepository: ProfileRepository.create()) {
    emit(
      const ProfileState(
        system: SystemDto(
          id: 1,
          units: Units.metric,
          theme: ThemeType.system,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
        ),
        isLoading: false,
        isInitiated: true,
      ),
    );
  }
}

Future<void> _settleDb(
  WidgetTester tester, {
  ExerciseCubit? exerciseCubit,
  ExerciseRecordCubit? recordCubit,
}) async {
  bool isBusy() =>
      (exerciseCubit != null && exerciseCubit.state.isLoading) ||
      (recordCubit != null &&
          (recordCubit.state.isLoading ||
              recordCubit.state.isLoadingRecords ||
              recordCubit.state.isLoadingLatest ||
              recordCubit.state.isLoadingActiveGoal ||
              recordCubit.state.isLoadingGoals ||
              recordCubit.state.isLoadingActiveCardioGoal ||
              recordCubit.state.isLoadingCardioGoals));

  await tester.runAsync(() async {
    for (var pass = 0; pass < 3; pass++) {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      var attempts = 0;
      while (isBusy() && attempts < 100) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        attempts++;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(CardioGoal.table);
      await txn.delete(CardioExerciseRecord.table);
      await txn.delete(StrengthExerciseRecord.table);
      await txn.delete(ExerciseRecord.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(Exercise.table);
    });
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets(
    'ExerciseRecordsListScreen supports cardio empty state, create, chart metric toggle, inline edit, and delete',
    (tester) async {
      final runId = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        return insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Track Run',
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        );
      }))!;

      final exerciseCubit = ExerciseCubit(
        exerciseRepository: ExerciseRepository.create(),
      );
      final recordCubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      final profileCubit = _TestProfileCubit();
      addTearDown(() async {
        await exerciseCubit.close();
        await recordCubit.close();
        await profileCubit.close();
      });

      final router = GoRouter(
        initialLocation: Routes.exerciseRecords.name.replaceFirst(
          ':id',
          runId.toString(),
        ),
        routes: [
          GoRoute(
            path: Routes.exerciseRecords.name,
            builder: (context, state) => ExerciseRecordsListScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      // Empty state for cardio exercise
      expect(find.text('No Track Run records'), findsOneWidget);
      expect(find.text('ADD YOUR FIRST RECORD'), findsOneWidget);

      // Open create modal -> shows CardioExerciseRecordForm
      await tester.tap(find.text('ADD YOUR FIRST RECORD'));
      await tester.pumpAndSettle();
      expect(find.byType(CardioExerciseRecordForm), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-record-quantity-input')),
        '5',
      );
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      expect(find.byType(CardioExerciseRecordForm), findsNothing);
      expect(find.byType(CardioMetricsLabel), findsWidgets);
      expect(find.textContaining('5 km'), findsWidgets);

      // Chart renders with cardio metric toggle; quantity-only record has no
      // duration so Duration tab shows empty-metric state while keeping toggle.
      expect(find.byType(ExerciseRecordsChart), findsOneWidget);
      final chartToggle = find.byKey(
        const ValueKey('cardio-chart-metric-toggle'),
      );
      expect(chartToggle, findsOneWidget);
      await tester.tap(
        find.descendant(of: chartToggle, matching: find.text('Duration')),
      );
      await tester.pumpAndSettle();
      expect(find.text('No duration records'), findsOneWidget);
      expect(chartToggle, findsOneWidget);

      // Adding a record with duration plots Duration (min) without error
      await tester.runAsync(() async {
        await recordCubit.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 6,
              durationSecs: 1800,
            ),
            recordDate: DateTime.now(),
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );
      expect(find.textContaining('Duration (min)'), findsOneWidget);

      // Inline edit from LatestExerciseRecordCard
      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CardioExerciseRecordForm), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('cardio-record-quantity-input')),
        '10',
      );
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      expect(find.textContaining('10 km'), findsWidgets);

      // Delete both records via confirmation dialog -> returns to empty state
      for (var i = 0; i < 2; i++) {
        await tester.tap(
          find.byKey(const ValueKey('latest-exercise-record-delete')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('DELETE'));
        });
        await _settleDb(
          tester,
          exerciseCubit: exerciseCubit,
          recordCubit: recordCubit,
        );
      }

      expect(find.text('No Track Run records'), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseProgressScreen starts on Strength and toggles to Cardio with real SQLite data',
    (tester) async {
      final repo = ExerciseRecordRepository.create();
      final now = DateTime.now();
      final runId = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        final benchId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Bench Press',
            type: ExerciseType.strength,
          ),
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );
        final cardioId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Park Run',
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        );
        await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: benchId,
            details: StrengthExerciseRecordDetails.create(
              weight: 80000,
              reps: 5,
            ),
            recordDate: now,
          ),
        );
        return cardioId;
      }))!;

      final recordCubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      final profileCubit = _TestProfileCubit();
      addTearDown(() async {
        await recordCubit.close();
        await profileCubit.close();
      });

      final router = GoRouter(
        initialLocation: Routes.exerciseProgress.name,
        routes: [
          GoRoute(
            path: Routes.exerciseProgress.name,
            builder: (context, state) => const ExerciseProgressScreen(),
          ),
          GoRoute(
            path: Routes.exercises.name,
            builder: (context, state) =>
                const Scaffold(body: Text('Exercises')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);

      // Defaults to Strength
      expect(find.textContaining('Bench Press'), findsWidgets);
      expect(find.text('No cardio records'), findsNothing);

      // Toggle to Cardio -> empty cardio state
      final toggle = find.byKey(
        const ValueKey('exercise-progress-type-toggle'),
      );
      await tester.runAsync(() async {
        await tester.tap(
          find.descendant(of: toggle, matching: find.text('Cardio')),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);
      expect(find.text('No cardio records'), findsOneWidget);

      // Create a cardio record and verify Cardio tab updates
      await tester.runAsync(() async {
        await recordCubit.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 7,
              durationSecs: 2100,
            ),
            recordDate: now,
          ),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);
      expect(find.textContaining('Park Run'), findsWidgets);
      expect(find.textContaining('7 km'), findsWidgets);
      expect(find.textContaining('Bench Press'), findsNothing);
    },
  );

  testWidgets(
    'ExerciseDetailScreen exposes Log Progress and Create Goal for cardio exercises, passes configured goal metrics, and refreshes unit lock on return',
    (tester) async {
      final runId = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        return insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Rowing',
            type: ExerciseType.cardio,
            createdBy: CreatedBy.user,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        );
      }))!;

      final exerciseCubit = ExerciseCubit(
        exerciseRepository: ExerciseRepository.create(),
      );
      final recordCubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      final profileCubit = _TestProfileCubit();
      addTearDown(() async {
        await exerciseCubit.close();
        await recordCubit.close();
        await profileCubit.close();
      });

      final router = GoRouter(
        initialLocation: ExerciseDetailScreen.location(
          runId,
          type: ExerciseType.cardio,
        ),
        routes: [
          GoRoute(
            path: Routes.exerciseDetail.name,
            builder: (context, state) => ExerciseDetailScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
              exerciseType: ExerciseType.cardio,
            ),
          ),
          GoRoute(
            path: Routes.exerciseRecords.name,
            builder: (context, state) => Scaffold(
              body: Column(
                children: [
                  Text('Records route ${state.pathParameters['id']}'),
                  ElevatedButton(
                    onPressed: () async {
                      await recordCubit.createExerciseRecord(
                        ExerciseRecordInput(
                          exerciseId: runId,
                          details: const CardioExerciseRecordDetails(
                            mode: CardioBaseMode.time,
                            quantity: 5,
                            durationSecs: 1500,
                          ),
                          recordDate: DateTime.now(),
                        ),
                      );
                      if (context.mounted) context.pop();
                    },
                    child: const Text('LOG AND POP'),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: Routes.exerciseGoals.name,
            builder: (context, state) => Scaffold(
              body: Text('Goals route ${state.uri.queryParameters['type']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      expect(find.text('LOG PROGRESS'), findsOneWidget);
      expect(find.text('CREATE GOAL'), findsOneWidget);
      expect(exerciseCubit.state.selectedExercise?.isCardioUnitLocked, isFalse);

      // Opening Create Goal passes the exercise's configured defaultMode & unit.
      await tester.tap(
        find.byKey(const ValueKey('exercise-create-goal-button')),
      );
      await tester.pumpAndSettle();
      final goalModal = tester.widget<CreateCardioGoalModal>(
        find.byType(CreateCardioGoalModal),
      );
      expect(goalModal.initialMode, CardioBaseMode.time);
      expect(goalModal.initialUnit, 'km');
      expect(find.text('Min Quantity (km, optional)'), findsOneWidget);
      expect(find.textContaining('units'), findsNothing);

      // Dismiss modal
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Pushing to Log Progress, creating a cardio record, and popping back
      // refreshes ExerciseCubit so isCardioUnitLocked reflects the new record.
      await tester.runAsync(() async {
        await tester.tap(find.text('LOG PROGRESS'));
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('LOG AND POP'));
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      expect(exerciseCubit.state.selectedExercise?.isCardioUnitLocked, isTrue);
      await tester.runAsync(() async {
        await tester.tap(find.text('EDIT'));
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );
      expect(
        find.byKey(const ValueKey('exercise-form-locked-cardio-unit-note')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'inline editor resets fields when a newer cardio record is created while editing',
    (tester) async {
      final repo = ExerciseRecordRepository.create();
      final now = DateTime.now();
      final olderDate = now.subtract(const Duration(days: 2));

      final (runId, olderRecordId) = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        final id = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Tempo Run',
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        );
        final first = (await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: id,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: 1500,
            ),
            recordDate: olderDate,
          ),
        )).value;
        return (id, first.id);
      }))!;

      final exerciseCubit = ExerciseCubit(
        exerciseRepository: ExerciseRepository.create(),
      );
      final recordCubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      final profileCubit = _TestProfileCubit();
      addTearDown(() async {
        await exerciseCubit.close();
        await recordCubit.close();
        await profileCubit.close();
      });

      final router = GoRouter(
        initialLocation: Routes.exerciseRecords.name.replaceFirst(
          ':id',
          runId.toString(),
        ),
        routes: [
          GoRoute(
            path: Routes.exerciseRecords.name,
            builder: (context, state) => ExerciseRecordsListScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      // Open inline editor on the older 5 km record
      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CardioExerciseRecordForm), findsOneWidget);

      final initialQtyField = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const ValueKey('cardio-record-quantity-input')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(initialQtyField.controller?.text, '5');

      // While inline editor stays open, create a newer 12 km record
      await tester.runAsync(() async {
        await recordCubit.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 12,
              durationSecs: 3300,
            ),
            recordDate: now,
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      final newerRecordId = recordCubit.state.latestExerciseRecord!.id;
      expect(newerRecordId, isNot(olderRecordId));

      // Form must reset to the newly created 12 km record instead of keeping stale '5'
      final updatedQtyField = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const ValueKey('cardio-record-quantity-input')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(updatedQtyField.controller?.text, '12');

      // Submitting updates the newer record with its own 12 km value (no overwrite with 5)
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      final (reloadedOlder, reloadedNewer) = (await tester.runAsync(() async {
        final oldRec = (await repo.getExerciseRecord(olderRecordId)).value;
        final newRec = (await repo.getExerciseRecord(newerRecordId)).value;
        return (oldRec, newRec);
      }))!;
      expect(
        reloadedOlder.getDetails<CardioExerciseRecordDetails>()?.quantity,
        5,
      );
      expect(
        reloadedNewer.getDetails<CardioExerciseRecordDetails>()?.quantity,
        12,
      );
    },
  );

  testWidgets(
    'cardio record create, edit modal, and inline update card display SnackBar errors on save failure',
    (tester) async {
      final repo = ExerciseRecordRepository.create();
      final exerciseRepo = ExerciseRepository.create();
      final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.md);
      final theme = ThemeData.light();

      final (exerciseDto, recordDto) = (await tester.runAsync(() async {
        final db = await testDatabase.db;
        final id = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Error Run',
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        );
        final createdRecord = (await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: id,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: 1500,
            ),
            recordDate: DateTime(2026, 11, 10),
          ),
        )).value;
        final exercise = (await exerciseRepo.getExercise(id)).value;
        return (exercise, createdRecord);
      }))!;

      // Delete the exercise so createExerciseRecord & updateExerciseRecord fail with notFound
      await tester.runAsync(() async {
        final db = await testDatabase.db;
        await db.delete(
          Exercise.table,
          where: '${ExerciseColumns.id.value} = ?',
          whereArgs: [exerciseDto.id],
        );
      });

      final recordCubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(recordCubit.close);

      // 1) CreateExerciseRecordModal shows SnackBar with repository error and stays open
      await tester.pumpWidget(
        BlocProvider<ExerciseRecordCubit>.value(
          value: recordCubit,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => CreateExerciseRecordModal(
                        theme: theme,
                        sizes: sizes,
                        units: Units.metric,
                        exercise: exerciseDto,
                      ),
                    );
                  },
                  child: const Text('OPEN CREATE'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN CREATE'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('cardio-record-quantity-input')),
        '7',
      );
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);

      expect(find.byType(CreateExerciseRecordModal), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text('Exercise with id ${exerciseDto.id} not found'),
        findsOneWidget,
      );

      // 2) EditExerciseRecordModal shows SnackBar with repository error and stays open
      await tester.pumpWidget(
        BlocProvider<ExerciseRecordCubit>.value(
          value: recordCubit,
          child: MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => EditExerciseRecordModal(
                        theme: theme,
                        sizes: sizes,
                        isLoading: false,
                        units: Units.metric,
                        exercise: exerciseDto,
                        record: recordDto,
                      ),
                    );
                  },
                  child: const Text('OPEN EDIT'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OPEN EDIT'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);

      expect(find.byType(EditExerciseRecordModal), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text('Exercise record with id ${recordDto.id} not found'),
        findsOneWidget,
      );

      // 3) UpdateExerciseRecordCard shows SnackBar with repository error and does not close
      var closed = false;
      await tester.pumpWidget(
        BlocProvider<ExerciseRecordCubit>.value(
          value: recordCubit,
          child: MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: UpdateExerciseRecordCard(
                  theme: theme,
                  sizes: sizes,
                  isLoading: false,
                  units: Units.metric,
                  exercise: exerciseDto,
                  record: recordDto,
                  onClose: () {
                    closed = true;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(tester, recordCubit: recordCubit);

      expect(closed, isFalse);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text('Exercise record with id ${recordDto.id} not found'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'inline editor closes when saving the latest record makes a different record latest',
    (tester) async {
      final repo = ExerciseRecordRepository.create();
      final today = DateTime.now();
      final yesterday = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(const Duration(days: 1));
      final earlierDate = DateTime(
        yesterday.year,
        yesterday.month,
        yesterday.day,
        12,
      );
      final latestDate = DateTime(
        yesterday.year,
        yesterday.month,
        yesterday.day,
        18,
      );

      final (runId, earlierRecordId, latestRecordId) = (await tester.runAsync(
        () async {
          final db = await testDatabase.db;
          final id = await insertExerciseWithDetails(
            db,
            exercise: Exercise.create(
              name: 'Date Shift Run',
              type: ExerciseType.cardio,
            ),
            details: const CardioExerciseDetails(
              defaultMode: CardioBaseMode.units,
              unitType: CardioUnitType.distance,
              unit: 'km',
            ),
          );
          final earlier = (await repo.createExerciseRecord(
            ExerciseRecordInput(
              exerciseId: id,
              details: const CardioExerciseRecordDetails(
                mode: CardioBaseMode.units,
                quantity: 5,
                durationSecs: 1500,
              ),
              recordDate: earlierDate,
            ),
          )).value;
          final latest = (await repo.createExerciseRecord(
            ExerciseRecordInput(
              exerciseId: id,
              details: const CardioExerciseRecordDetails(
                mode: CardioBaseMode.units,
                quantity: 8,
                durationSecs: 2400,
              ),
              recordDate: latestDate,
            ),
          )).value;
          return (id, earlier.id, latest.id);
        },
      ))!;

      final exerciseCubit = ExerciseCubit(
        exerciseRepository: ExerciseRepository.create(),
      );
      final recordCubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      final profileCubit = _TestProfileCubit();
      addTearDown(() async {
        await exerciseCubit.close();
        await recordCubit.close();
        await profileCubit.close();
      });

      final router = GoRouter(
        initialLocation: Routes.exerciseRecords.name.replaceFirst(
          ':id',
          runId.toString(),
        ),
        routes: [
          GoRoute(
            path: Routes.exerciseRecords.name,
            builder: (context, state) => ExerciseRecordsListScreen(
              exerciseId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<ExerciseRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      expect(recordCubit.state.latestExerciseRecord?.id, latestRecordId);

      // Open inline editor on the 18:00 (8 km) latest record
      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UpdateExerciseRecordCard), findsOneWidget);

      // Pick the date via date picker -> sets recordDate to 00:00 (earlier than the 12:00 5 km record)
      await tester.tap(find.byKey(const ValueKey('cardio-record-date-input')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cardio-record-submit-button')),
        );
      });
      await _settleDb(
        tester,
        exerciseCubit: exerciseCubit,
        recordCubit: recordCubit,
      );

      // The 12:00 (5 km) record is now latest, and the inline editor must be closed
      expect(recordCubit.state.latestExerciseRecord?.id, earlierRecordId);
      expect(find.byType(UpdateExerciseRecordCard), findsNothing);
      expect(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
        findsOneWidget,
      );
    },
  );
}
