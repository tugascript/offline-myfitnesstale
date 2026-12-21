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
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/active_workout_plan_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'recovers latest draft after failed autosave and blocks exit when clean draft delete fails',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Draft Recovery',
        preloadWorkouts: false,
      );

      var db = await DatabaseHelper().db;
      addTearDown(() async {
        final cleanupDb = await DatabaseHelper().db;
        await cleanupDb.execute('DROP TRIGGER IF EXISTS fail_draft_update');
        await cleanupDb.execute('DROP TRIGGER IF EXISTS fail_draft_delete');
      });
      final exerciseName = await _firstExerciseName(db);

      await harness.openQuickAction(
        tester,
        category: 'training',
        destination: 'workouts',
        page: find.textContaining('Workouts'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('workout-add')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('workout-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT'));
      await _enterField(tester, 'Name', 'Draft Recovery Workout');
      await tester.tap(find.text('CREATE WORKOUT'));
      await harness.pumpUntilFound(tester, find.text('ADD EXERCISE'));
      await tester.ensureVisible(find.text('ADD EXERCISE'));
      await tester.tap(find.text('ADD EXERCISE'));
      await harness.pumpUntilFound(tester, find.text(exerciseName));
      await tester.tap(find.text(exerciseName).first);
      await harness.pumpUntilAbsent(tester, find.byType(Dialog));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('3 sets × 8–12'),
      );
      await tester.ensureVisible(find.text('SAVE'));
      await tester.tap(find.text('SAVE'));
      await harness.pumpUntilFound(tester, find.text('START'));

      // Open workout editor and save Draft v1.
      await tester.ensureVisible(find.text('EDIT'));
      await tester.tap(find.text('EDIT'));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('workout-header-edit')),
      );
      await _updateWorkoutNameInHeader(tester, harness, 'Draft Recovery v1');
      await harness.pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );
      await _pumpUntilDraftContains(tester, db, 'Draft Recovery v1');

      // Block UPDATE on editor_drafts and make Edit v2.
      await db.execute('''
        CREATE TRIGGER fail_draft_update BEFORE UPDATE ON ${EditorDraft.table}
        BEGIN
          SELECT RAISE(ABORT, 'simulated draft update failure');
        END;
      ''');
      await _updateWorkoutNameInHeader(tester, harness, 'Draft Recovery v2');
      await tester.pump(const Duration(milliseconds: 500));
      await harness.pumpUntilFound(
        tester,
        find.text('Unsaved changes · Local draft failed to save'),
      );
      final staleRows = await db.query(EditorDraft.table);
      expect(staleRows, hasLength(1));
      expect(staleRows.first['payload'], contains('Draft Recovery v1'));

      // Clear trigger and background app — failed autosave must retry v2.
      await db.execute('DROP TRIGGER IF EXISTS fail_draft_update');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _pumpUntilDraftContains(tester, db, 'Draft Recovery v2');
      await harness.pumpUntilFound(
        tester,
        find.text('Unsaved changes · Draft saved locally'),
      );

      // Restart preserving SQLite data and confirm Draft v2 is recovered.
      await harness.restartPreservingData(tester);
      db = await DatabaseHelper().db;
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.openQuickAction(
        tester,
        category: 'training',
        destination: 'workouts',
        page: find.textContaining('Workouts'),
      );
      await harness.pumpUntilFound(tester, find.text('Draft Recovery Workout'));
      await tester.tap(find.text('Draft Recovery Workout').first);
      await harness.pumpUntilFound(tester, find.text('START'));
      await tester.ensureVisible(find.text('EDIT'));
      await tester.tap(find.text('EDIT'));
      // Wait for resume dialog after restart and restore Draft v2.
      final resumeButton = find.textContaining('RESUME');
      await harness.pumpUntilFound(tester, resumeButton);
      await tester.tap(resumeButton.first);
      await harness.pumpUntilFound(tester, find.text('Draft Recovery v2'));

      // Block DELETE on editor_drafts and revert header back to clean.
      await db.execute('''
        CREATE TRIGGER fail_draft_delete BEFORE DELETE ON ${EditorDraft.table}
        BEGIN
          SELECT RAISE(ABORT, 'simulated draft delete failure');
        END;
      ''');
      await _updateWorkoutNameInHeader(
        tester,
        harness,
        'Draft Recovery Workout',
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(await db.query(EditorDraft.table), isNotEmpty);

      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(
        tester,
        find.text('Could not update draft.'),
      );
      expect(find.text('SAVE'), findsOneWidget);

      // Clear trigger and exit cleanly.
      await db.execute('DROP TRIGGER IF EXISTS fail_draft_delete');
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('START'));
      expect(await db.query(EditorDraft.table), isEmpty);
    },
  );

  testWidgets(
    'queues plan skip undo behind in-flight operations and surfaces error when plan is deleted in flight',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Plan Undo Journey',
        preloadWorkouts: true,
      );

      final db = await DatabaseHelper().db;
      final workoutNames = await _firstWorkoutNames(db, 2);

      await tester.pump(const Duration(milliseconds: 500));
      await harness.selectBottomNavigation(tester, 'Plan');
      await harness.pumpUntilFound(tester, find.text('No Active Workout Plan'));
      await tester.tap(find.byKey(const ValueKey('current-plan-browse-plans')));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('workout-plan-add')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT PLAN'));
      await _enterField(tester, 'Name', 'Undo Journey Plan');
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

      await tester.ensureVisible(find.text('START'));
      await tester.tap(find.text('START'));
      final activeScreen = find.byType(ActiveWorkoutPlanScreen);
      await harness.pumpUntilFound(
        tester,
        find.descendant(of: activeScreen, matching: find.text(workoutNames[0])),
      );

      final plan = await db.query(
        WorkoutPlan.table,
        where: 'name = ?',
        whereArgs: ['Undo Journey Plan'],
      );
      final planId = plan.single['id'] as int;
      final planRecords = await db.query(
        WorkoutPlanRecord.table,
        where: 'workout_plan_id = ? AND status = ?',
        whereArgs: [planId, 'in_progress'],
      );
      final planRecordId = planRecords.single['id'] as int;
      final cubit = BlocProvider.of<WorkoutPlanRecordCubit>(
        tester.element(activeScreen),
      );

      // Skip Workout 1 via UI, then tap Undo while an overlapping refresh runs.
      await _skipFirstWorkout(tester, harness, db, cubit);
      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkoutRecord.table,
          'workout_plan_record_id = ? AND status = ?',
          [planRecordId, 'skipped'],
        ),
        1,
      );

      final refreshFuture = cubit.getLatestActivePlanRecord();
      expect(cubit.state.isLoading, isTrue);
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await refreshFuture;
      await _pumpUntilSkippedCount(db, tester, planRecordId, 0);
      await _pumpUntilNotLoading(cubit, tester);
      expect(cubit.state.isLoading, isFalse);

      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkoutRecord.table,
          'workout_plan_record_id = ? AND status = ?',
          [planRecordId, 'skipped'],
        ),
        0,
      );

      // Skip again, then tap Undo while plan record deletion is in flight.
      await _skipFirstWorkout(tester, harness, db, cubit);
      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkoutRecord.table,
          'workout_plan_record_id = ? AND status = ?',
          [planRecordId, 'skipped'],
        ),
        1,
      );

      final deleteFuture = cubit.deleteWorkoutPlanRecord(planRecordId);
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await deleteFuture;
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'Could not undo skip because this plan is no longer active.',
          ),
        ),
      );
    },
  );
}

Future<void> _updateWorkoutNameInHeader(
  WidgetTester tester,
  DeviceTestHarness harness,
  String newName,
) async {
  final editButton = find.byKey(const ValueKey('workout-header-edit'));
  await harness.pumpUntilFound(tester, editButton);
  await tester.ensureVisible(editButton);
  await tester.tap(editButton);
  await harness.pumpUntilFound(tester, find.text('UPDATE WORKOUT'));
  await _enterField(tester, 'Name', newName);
  await tester.ensureVisible(find.text('UPDATE WORKOUT'));
  await tester.tap(find.text('UPDATE WORKOUT'));
  await harness.pumpUntilAbsent(tester, find.text('UPDATE WORKOUT'));
}

Future<void> _skipFirstWorkout(
  WidgetTester tester,
  DeviceTestHarness harness,
  Database db,
  WorkoutPlanRecordCubit cubit,
) async {
  final menu = find.byKey(const ValueKey('active-plan-workout-actions-1'));
  await harness.pumpUntilFound(tester, menu);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pump(const Duration(milliseconds: 300));
  await harness.pumpUntilFound(tester, find.text('Skip Workout'));
  await tester.tap(find.text('Skip Workout').last);
  final dialog = find.byType(AppConfirmationDialog);
  await harness.pumpUntilFound(tester, dialog);
  final confirmButton = find.descendant(
    of: dialog,
    matching: find.widgetWithText(AppTextButton, 'SKIP WORKOUT'),
  );
  await harness.pumpUntilFound(tester, confirmButton);
  await tester.tap(confirmButton);
  await harness.pumpUntilAbsent(tester, dialog);
  try {
    await harness.pumpUntilFound(
      tester,
      find.text('Undo'),
      timeout: const Duration(seconds: 10),
    );
  } on TestFailure {
    final rows = await db.query(WorkoutPlanWorkoutRecord.table);
    final snackBars = find.byType(SnackBar).evaluate().length;
    final skippedText = find.textContaining('Skipped').evaluate().length;
    final weeks = cubit.state.currentPlanRecord.currentPlanRecord?.weeks;
    throw TestFailure(
      'Timed out waiting for Undo snackbar. '
      'snackBars=$snackBars, skippedText=$skippedText, '
      'cubit.state.error=${cubit.state.error?.description}, '
      'weeks=$weeks, '
      'workout_plan_workout_records=$rows',
    );
  }
}

Future<void> _pumpUntilDraftContains(
  WidgetTester tester,
  Database db,
  String expected,
) async {
  for (var i = 0; i < 40; i++) {
    final rows = await db.query(EditorDraft.table);
    if (rows.any((r) => (r['payload'] as String).contains(expected))) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  final rows = await db.query(EditorDraft.table);
  fail('Timed out waiting for draft containing "$expected". Got: $rows');
}

Future<void> _pumpUntilSkippedCount(
  Database db,
  WidgetTester tester,
  int planRecordId,
  int expected,
) async {
  var lastCount = -1;
  for (var i = 0; i < 40; i++) {
    lastCount = await _countWhere(
      db,
      WorkoutPlanWorkoutRecord.table,
      'workout_plan_record_id = ? AND status = ?',
      [planRecordId, 'skipped'],
    );
    if (lastCount == expected) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail(
    'Timed out waiting for skipped count $expected on plan record $planRecordId. Last count: $lastCount',
  );
}

Future<void> _pumpUntilNotLoading(
  WorkoutPlanRecordCubit cubit,
  WidgetTester tester,
) async {
  for (var i = 0; i < 40; i++) {
    if (!cubit.state.isLoading) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('Timed out waiting for WorkoutPlanRecordCubit to finish loading.');
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label).first;
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<String> _firstExerciseName(Database db) async {
  final rows = await db.query(Exercise.table, orderBy: 'id ASC', limit: 1);
  return rows.single['name'] as String;
}

Future<List<String>> _firstWorkoutNames(Database db, int count) async {
  final rows = await db.query(
    Workout.table,
    orderBy: 'name COLLATE NOCASE ASC',
    limit: count,
  );
  return rows.map((row) => row['name'] as String).toList();
}

Future<int> _countWhere(
  Database db,
  String table,
  String where,
  List<Object?> args,
) async {
  final rows = await db.query(table, where: where, whereArgs: args);
  return rows.length;
}
