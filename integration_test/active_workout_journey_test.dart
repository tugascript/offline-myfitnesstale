import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_rest_timer.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_workout_draft.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'active workout redesign supports live targets, negative rest overtime, pause/resume drafts, and cardio flow on device',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Active Workout E2E',
        preloadWorkouts: false,
      );

      var db = await DatabaseHelper().db;
      final strengthExerciseId = await _firstExerciseIdByType(
        db,
        ExerciseType.strength.value,
      );
      final exerciseRepo = ExerciseRepository.create();
      final cardioEx1Result = await exerciseRepo.createExercise(
        const ExerciseInput(
          name: 'E2E Treadmill Sprint',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        ),
      );
      expect(cardioEx1Result.isOk(), isTrue);
      final cardioEx2Result = await exerciseRepo.createExercise(
        const ExerciseInput(
          name: 'E2E Rowing Meters',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        ),
      );
      expect(cardioEx2Result.isOk(), isTrue);
      final cardioEx1Id = cardioEx1Result.value.id;
      final cardioEx2Id = cardioEx2Result.value.id;

      final workoutRepo = WorkoutRepository.create();
      final strengthResult = await workoutRepo.batchUpsertWorkoutSets(
        creation: const WorkoutInput(
          name: 'Active Strength E2E',
          difficulty: Difficulty.intermediate,
          editorType: EditorType.basic,
        ),
        workoutId: 0,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 2,
            maxRestSecs: 3,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                exerciseId: strengthExerciseId,
                position: 1,
                minReps: 8,
                maxReps: 10,
                targets: const [
                  WorkoutSetExerciseTargetInput(
                    targetReps: 10,
                    targetWeight: 80000,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      expect(strengthResult.isOk(), isTrue);
      final strengthWorkoutId = strengthResult.value;

      final cardioResult = await workoutRepo.batchUpsertCardioWorkoutSets(
        creation: const WorkoutInput(
          name: 'Active Cardio E2E',
          difficulty: Difficulty.beginner,
          editorType: EditorType.cardio,
        ),
        workoutId: 0,
        inputs: [
          WorkoutCardioSetUpsertInput(
            setType: CardioSetType.interval,
            position: 1,
            restSecs: 2,
            rounds: 1,
            exercises: [
              WorkoutCardioSetExerciseUpsertInput(
                position: 1,
                exerciseId: cardioEx1Id,
                restSecs: 2,
                mode: CardioBaseMode.time,
                quantity: 5,
              ),
              WorkoutCardioSetExerciseUpsertInput(
                position: 2,
                exerciseId: cardioEx2Id,
                restSecs: 0,
                mode: CardioBaseMode.units,
                quantity: 10,
              ),
            ],
          ),
        ],
      );
      expect(cardioResult.isOk(), isTrue);
      final cardioWorkoutId = cardioResult.value.id;

      // 1) Strength active workout flow
      await harness.goAndWait(
        tester,
        location: '/workouts/$strengthWorkoutId/active',
        destination: find.text('LOG SET'),
      );
      final strengthRecordId = await _singleRecordId(db, strengthWorkoutId);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Target: 80 kg × 10'), findsOneWidget);
      expect(find.text('On target'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-weight-increment')));
      await tester.pump();
      expect(find.text('+2.5 kg'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('active-weight-input')),
        '75',
      );
      await tester.pump();
      expect(find.text('-5 kg'), findsOneWidget);
      expect(find.text('MATCH'), findsOneWidget);

      await tester.ensureVisible(find.text('MATCH'));
      await tester.tap(find.text('MATCH'));
      await tester.pump();
      expect(find.text('On target'), findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.ensureVisible(find.text('Effort'));
      await tester.tap(find.text('Effort'));
      await harness.pumpUntilFound(tester, find.text('DONE'));
      await tester.tap(find.text('DONE'));
      await harness.pumpUntilAbsent(tester, find.text('DONE'));

      await tester.tap(find.text('LOG SET'));
      await harness.pumpUntilFound(tester, find.byType(ActiveRestTimer));

      await tester.tap(find.byKey(const ValueKey('active-rest-plus-15')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('active-rest-minus-15')));
      await tester.pump();

      // Wait until rest timer crosses maxRestSecs (3s) into negative overtime
      await _pumpUntilFoundWithRealTime(
        tester,
        find.textContaining('-00:'),
        timeout: const Duration(seconds: 8),
      );
      expect(find.text('Over max'), findsOneWidget);

      // Pause/leave via PopScope -> Leave & resume later
      await tester.binding.handlePopRoute();
      await harness.pumpUntilFound(tester, find.text('Leave workout?'));
      await tester.ensureVisible(find.text('LEAVE & RESUME LATER'));
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await harness.pumpUntilAbsent(tester, find.byType(ActiveRestTimer));

      expect(
        await _countWhere(db, EditorDraft.table, 'scope = ?', [
          activeWorkoutDraftScope(strengthRecordId),
        ]),
        1,
      );

      // Restart app preserving SQLite and verify rest timer restores
      await harness.restartPreservingData(tester);
      db = await DatabaseHelper().db;
      await harness.goAndWait(
        tester,
        location: '/workouts/$strengthWorkoutId/active',
        destination: find.byType(ActiveRestTimer),
      );

      await tester.tap(find.text('NEXT SET'));
      await harness.pumpUntilFound(tester, find.text('LOG SET'));
      expect(find.text('S1 80×10 ✓'), findsOneWidget);
      expect(await _recordTotalRestSecs(db, strengthRecordId), greaterThan(0));

      // Finish via AppBar overflow menu
      await tester.tap(find.byTooltip('Workout actions'));
      await harness.pumpUntilFound(tester, find.text('Finish Workout'));
      await tester.tap(find.text('Finish Workout'));
      await harness.pumpUntilFound(tester, find.text('COMPLETE WORKOUT'));
      await tester.tap(find.text('YES'));
      await harness.pumpUntilFound(tester, find.text('START WORKOUT'));

      expect(
        await _countWhere(db, WorkoutRecord.table, 'id = ? AND status = ?', [
          strengthRecordId,
          'completed',
        ]),
        1,
      );
      expect(
        await _countWhere(db, EditorDraft.table, 'scope = ?', [
          activeWorkoutDraftScope(strengthRecordId),
        ]),
        0,
      );

      // 2) Cardio active workout flow
      await harness.goAndWait(
        tester,
        location: '/workouts/$cardioWorkoutId/active',
        destination: find.text('PAUSE'),
      );
      final cardioRecordId = await _singleRecordId(db, cardioWorkoutId);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.ensureVisible(find.text('PAUSE'));
      await tester.tap(find.text('PAUSE'));
      await harness.pumpUntilFound(tester, find.text('RESUME'));

      await tester.binding.handlePopRoute();
      await harness.pumpUntilFound(tester, find.text('Leave workout?'));
      await tester.ensureVisible(find.text('LEAVE & RESUME LATER'));
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await harness.pumpUntilAbsent(tester, find.text('RESUME'));

      await harness.restartPreservingData(tester);
      db = await DatabaseHelper().db;
      await harness.goAndWait(
        tester,
        location: '/workouts/$cardioWorkoutId/active',
        destination: find.text('RESUME'),
      );

      await tester.tap(find.text('COMPLETE & NEXT'));
      await harness.pumpUntilFound(tester, find.byType(ActiveRestTimer));
      await tester.tap(find.text('NEXT'));
      await harness.pumpUntilFound(tester, find.text('FINISH WORKOUT'));
      await tester.tap(find.text('FINISH WORKOUT'));
      await harness.pumpUntilFound(tester, find.text('START WORKOUT'));

      expect(
        await _countWhere(db, WorkoutRecord.table, 'id = ? AND status = ?', [
          cardioRecordId,
          'completed',
        ]),
        1,
      );
      expect(
        await _countWhere(db, EditorDraft.table, 'scope = ?', [
          activeWorkoutDraftScope(cardioRecordId),
        ]),
        0,
      );
    },
  );
}

Future<void> _pumpUntilFoundWithRealTime(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<int> _firstExerciseIdByType(Database db, String type) async {
  final rows = await db.query(
    Exercise.table,
    columns: ['id'],
    where: 'type = ?',
    whereArgs: [type],
    orderBy: 'id ASC',
    limit: 1,
  );
  expect(rows, isNotEmpty);
  return rows.first['id'] as int;
}

Future<int> _singleRecordId(Database db, int workoutId) async {
  final rows = await db.query(
    WorkoutRecord.table,
    columns: ['id'],
    where: 'workout_id = ?',
    whereArgs: [workoutId],
  );
  expect(rows, hasLength(1));
  return rows.single['id'] as int;
}

Future<int> _recordTotalRestSecs(Database db, int recordId) async {
  final rows = await db.query(
    WorkoutRecord.table,
    columns: ['total_rest_secs'],
    where: 'id = ?',
    whereArgs: [recordId],
    limit: 1,
  );
  expect(rows, hasLength(1));
  return rows.single['total_rest_secs'] as int;
}

Future<int> _countWhere(
  Database db,
  String table,
  String where,
  List<Object?> whereArgs,
) async {
  return Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM $table WHERE $where',
          whereArgs,
        ),
      ) ??
      0;
}
