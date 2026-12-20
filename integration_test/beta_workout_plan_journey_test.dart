import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/active_workout_plan_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_history_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/history/workout_plan_record_history.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'creates and edits a plan, completes scheduled live and manual workouts, and restores history',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Plan Journey',
        preloadWorkouts: true,
      );

      var db = await DatabaseHelper().db;
      final workoutNames = await _firstWorkoutNames(db, 2);

      await tester.pump(const Duration(milliseconds: 500));
      await harness.selectBottomNavigation(tester, 'Plan');
      await harness.pumpUntilFound(tester, find.text('No Active Workout Plan'));
      await tester.tap(find.byKey(const ValueKey('current-plan-browse-plans')));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('Workout Plans'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('workout-plan-add')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT PLAN'));
      await _enterField(tester, 'Name', 'Journey Plan Updated');
      await tester.tap(
        find.byKey(const ValueKey('workout-plan-form-editor-mode')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advanced').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('CREATE WORKOUT PLAN'));
      await harness.pumpUntilFound(tester, find.text('ADD BLOCK'));
      await tester.ensureVisible(find.text('ADD BLOCK'));
      await tester.tap(find.text('ADD BLOCK'));
      await harness.pumpUntilFound(tester, find.text('Monday'));
      expect(find.text('Unscheduled'), findsNWidgets(7));
      await tester.ensureVisible(find.text('Monday'));
      await tester.tap(find.text('Monday'));
      await harness.pumpUntilFound(tester, find.text('Add Workout'));
      await tester.ensureVisible(find.text('Add Workout'));
      await tester.tap(find.text('Add Workout'));
      await harness.pumpUntilFound(tester, find.text('Select Workout'));
      await tester.ensureVisible(find.text('Select Workout').last);
      await tester.tap(find.text('Select Workout').last);
      await harness.pumpUntilFound(tester, find.text(workoutNames[0]));
      await tester.tap(find.text(workoutNames[0]).last);
      await harness.pumpUntilAbsent(tester, find.byType(Dialog));

      await tester.ensureVisible(find.text('Add Workout'));
      await tester.tap(find.text('Add Workout'));
      await harness.pumpUntilFound(tester, find.text('Select Workout'));
      await tester.ensureVisible(find.text('Select Workout').last);
      await tester.tap(find.text('Select Workout').last);
      await harness.pumpUntilFound(tester, find.text(workoutNames[1]));
      await tester.tap(find.text(workoutNames[1]).last);
      await harness.pumpUntilAbsent(tester, find.byType(Dialog));

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await harness.pumpUntilAbsent(tester, find.text('DONE'));
      final savePlan = find.text('SAVE');
      await tester.ensureVisible(savePlan);
      await tester.tap(savePlan);
      await harness.pumpUntilFound(tester, find.text('START'));

      final plan = await _planByName(db, 'Journey Plan Updated');
      final planId = plan['id'] as int;
      final planVersion = plan['version'] as int;
      expect(
        await _countWhere(
          db,
          WorkoutPlanWeek.table,
          'workout_plan_id = ? AND plan_version = ?',
          [planId, planVersion],
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanDay.table,
          'workout_plan_id = ? AND plan_version = ?',
          [planId, planVersion],
        ),
        7,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanDay.table,
          'workout_plan_id = ? AND plan_version = ? AND is_rest_day = 0',
          [planId, planVersion],
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkout.table,
          'workout_plan_id = ? AND plan_version = ?',
          [planId, planVersion],
        ),
        2,
      );

      await tester.ensureVisible(find.text('START'));
      await tester.tap(find.text('START'));
      final activeScreen = find.byType(ActiveWorkoutPlanScreen);
      await harness.pumpUntilFound(
        tester,
        find.descendant(of: activeScreen, matching: find.text(workoutNames[0])),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(of: activeScreen, matching: find.text('START')),
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanRecord.table,
          'workout_plan_id = ? AND status = ?',
          [planId, 'in_progress'],
        ),
        1,
      );

      await harness.restartPreservingData(tester);
      db = await DatabaseHelper().db;
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 500));
      await harness.selectBottomNavigation(tester, 'Plan');
      await harness.pumpUntilFound(tester, find.text(workoutNames[0]));
      await harness.pumpUntilFound(tester, find.text('START'));
      expect(
        await _countWhere(
          db,
          WorkoutPlanRecord.table,
          'workout_plan_id = ? AND status = ?',
          [planId, 'in_progress'],
        ),
        1,
      );

      await Scrollable.ensureVisible(
        tester.element(find.text('START').first),
        alignment: 0.5,
      );
      await harness.pumpUntilFound(
        tester,
        find.text('START').first.hitTestable(),
      );
      await tester.tap(find.text('START').first);
      await harness.pumpUntilFound(tester, find.text('LOG SET'));
      await tester.tap(find.byTooltip('Workout actions'));
      await harness.pumpUntilFound(tester, find.text('Finish Workout'));
      await tester.tap(find.text('Finish Workout'));
      await harness.pumpUntilFound(tester, find.text('COMPLETE WORKOUT'));
      await tester.tap(find.text('YES'));
      await harness.pumpUntilFound(tester, find.text('1/2 workouts'));
      await harness.pumpUntilFound(tester, find.text('LOG'));
      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkoutRecord.table,
          'workout_plan_record_id = (SELECT id FROM workout_plan_records WHERE workout_plan_id = ? LIMIT 1) AND status = ?',
          [planId, 'completed'],
        ),
        1,
      );

      final logWorkout = find.text('LOG');
      await Scrollable.ensureVisible(
        tester.element(logWorkout),
        alignment: 0.5,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(logWorkout);
      await harness.pumpUntilFound(tester, find.text('Create Workout Record'));
      await tester.pump(const Duration(milliseconds: 500));
      final saveRecord = find.text('SAVE WORKOUT RECORD');
      await tester.ensureVisible(saveRecord);
      await tester.tap(saveRecord);
      await harness.pumpUntilFound(
        tester,
        find.text('Workout record saved and added to the plan.'),
      );
      await harness.pumpUntilAbsent(tester, find.text('Create Workout Record'));

      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkoutRecord.table,
          'workout_plan_record_id = (SELECT id FROM workout_plan_records WHERE workout_plan_id = ? LIMIT 1) AND status = ?',
          [planId, 'completed'],
        ),
        2,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanRecord.table,
          'workout_plan_id = ? AND status = ?',
          [planId, 'completed'],
        ),
        1,
      );
      await harness.pumpUntilFound(tester, find.text('No Active Workout Plan'));
      expect(
        find.byKey(const ValueKey('current-plan-browse-plans')),
        findsOneWidget,
      );

      await harness.goAndWait(
        tester,
        location: WorkoutPlanHistoryScreen.location(planId),
        destination: find.byType(WorkoutPlanHistoryScreen),
      );
      await harness.pumpUntilFound(tester, find.text('Completed'));
      final versionLabel = find.descendant(
        of: find.byType(WorkoutPlanRecordHistory),
        matching: find.text('Version $planVersion'),
      );
      await harness.pumpUntilFound(tester, versionLabel);
      expect(versionLabel, findsOneWidget);

      await harness.restartPreservingData(tester);
      db = await DatabaseHelper().db;
      expect(
        await _countWhere(
          db,
          WorkoutPlanRecord.table,
          'workout_plan_id = ? AND status = ?',
          [planId, 'completed'],
        ),
        1,
      );
      await harness.goAndWait(
        tester,
        location: WorkoutPlanHistoryScreen.location(planId),
        destination: find.byType(WorkoutPlanHistoryScreen),
      );
      await harness.pumpUntilFound(tester, find.text('Completed'));
      expect(find.textContaining('Not Found'), findsNothing);
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<List<String>> _firstWorkoutNames(Database db, int limit) async {
  final rows = await db.query(
    Workout.table,
    columns: ['name'],
    orderBy: 'name COLLATE NOCASE ASC',
    limit: limit,
  );
  expect(rows.length, greaterThanOrEqualTo(limit));
  return rows.map((row) => row['name'] as String).toList();
}

Future<Map<String, Object?>> _planByName(Database db, String name) async {
  final rows = await db.query(
    WorkoutPlan.table,
    where: 'name = ?',
    whereArgs: [name],
    limit: 1,
  );
  expect(rows, hasLength(1));
  return rows.single;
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
