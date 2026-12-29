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

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/active_cardio_goal_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/edit_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/empty_active_cardio_goal_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/progress/exercise_progress_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/create_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/editors/edit_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/empty_exercise_record.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/active_strength_goal_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/create_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/edit_strength_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/strength_goal/empty_active_strength_goal_card.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'walks through Phase 3 exercise goals, records, and progress UI consistency flows',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Phase 3 Demo',
        preloadWorkouts: false,
      );

      // 1. Strength Goals — Empty state, guarded Create & Edit modals, AppButtonRow
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'exercise-goals',
        page: find.textContaining('Strength & Cardio Goals'),
      );
      await harness.pumpUntilFound(
        tester,
        find.text('No active strength goal'),
      );
      expect(
        find.descendant(
          of: find.byType(EmptyActiveStrengthGoalCard),
          matching: find.byType(AppIllustration),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Dirty-close discard guard on CreateStrengthGoalModal
      await tester.tap(find.byKey(const ValueKey('strength-goal-add-fab')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateStrengthGoalModal),
      );
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-weight-input'),
        '100',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _tapCloseInModal(tester, find.byType(CreateStrengthGoalModal));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateStrengthGoalModal),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Create Strength Goal via empty-state CTA
      await tester.tap(
        find.byKey(const ValueKey('strength-goal-set-active-button')),
      );
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateStrengthGoalModal),
      );
      await _selectFirstDropdownItem(
        tester,
        harness,
        dropdownKey: const ValueKey('strength-goal-exercise-dropdown'),
        within: find.byType(CreateStrengthGoalModal),
      );
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-weight-input'),
        '100',
      );
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-reps-input'),
        '5',
      );
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-name-input'),
        '100kg Bench Milestone',
      );
      final maxStrengthField = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const ValueKey('strength-goal-max-strength-input')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(maxStrengthField.controller?.text.trim(), isNotEmpty);

      final createStrengthSubmit = find.byKey(
        const ValueKey('strength-goal-submit-button'),
      );
      await _dismissKeyboardAndTap(tester, createStrengthSubmit);
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateStrengthGoalModal),
      );
      await harness.pumpUntilFound(tester, find.text('100kg Bench Milestone'));
      expect(
        find.descendant(
          of: find.byType(ActiveStrengthGoalCard),
          matching: find.byType(ProgressStatusBadge),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ActiveStrengthGoalCard),
          matching: find.byIcon(Icons.fitness_center),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('active-strength-goal-records-add-btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('active-strength-goal-records-btn')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Edit Strength Goal modal: dirty-close cancel keeps modal open, then save
      final editStrengthBtn = find.descendant(
        of: find.byType(ActiveStrengthGoalCard),
        matching: find.byType(AppEditIconButton),
      );
      await tester.tap(editStrengthBtn);
      await harness.pumpUntilFound(tester, find.byType(EditStrengthGoalModal));
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-name-input'),
        'Temp Goal',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _tapCloseInModal(tester, find.byType(EditStrengthGoalModal));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CANCEL'));
      await harness.pumpUntilAbsent(tester, find.text('DISCARD CHANGES?'));
      expect(find.byType(EditStrengthGoalModal), findsOneWidget);

      await _enterByKey(
        tester,
        const ValueKey('strength-goal-weight-input'),
        '110',
      );
      await _enterByKey(
        tester,
        const ValueKey('strength-goal-name-input'),
        '110kg Bench Goal',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('strength-goal-submit-button')),
      );
      await harness.pumpUntilAbsent(tester, find.byType(EditStrengthGoalModal));
      await harness.pumpUntilFound(tester, find.text('110kg Bench Goal'));
      await tester.pump(const Duration(milliseconds: 500));

      // 2. Exercise Records — Blank initial weight, prefill, direct modal edit, chart icon, history delete
      await tester.tap(
        find.byKey(const ValueKey('active-strength-goal-records-btn')),
      );
      await harness.pumpUntilFound(tester, find.textContaining('RECORDS'));
      await harness.pumpUntilFound(tester, find.byType(EmptyExerciseRecord));
      expect(
        find.descendant(
          of: find.byType(EmptyExerciseRecord),
          matching: find.byType(AppIllustration),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Verify initial weight is blank (not '0.00') + dirty-close guard
      await tester.tap(find.byKey(const ValueKey('exercise-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      expect(_weightFieldText(tester), isEmpty);
      await _enterField(tester, 'Weight', '80');
      await tester.pump(const Duration(milliseconds: 400));
      await _tapCloseInModal(tester, find.byType(CreateExerciseRecordModal));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Create first record
      await tester.tap(find.byKey(const ValueKey('exercise-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      await _enterField(tester, 'Weight', '80');
      await _dismissKeyboardAndTap(tester, find.text('CREATE EXERCISE RECORD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      await harness.pumpUntilFound(tester, find.textContaining('80.00 KG'));
      await harness.pumpUntilFound(tester, find.byType(ExerciseRecordsChart));
      expect(find.text('Est. 1RM (kg)'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExerciseRecordsChart),
          matching: find.byIcon(Icons.fitness_center),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Latest record opens EditExerciseRecordModal directly + dirty-close guard + save
      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await harness.pumpUntilFound(
        tester,
        find.byType(EditExerciseRecordModal),
      );
      expect(find.text('UPDATE EXERCISE RECORD'), findsOneWidget);
      await _enterField(tester, 'Weight', '85');
      await tester.pump(const Duration(milliseconds: 400));
      await _tapCloseInModal(tester, find.byType(EditExerciseRecordModal));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(EditExerciseRecordModal),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(
        find.byKey(const ValueKey('latest-exercise-record-edit')),
      );
      await harness.pumpUntilFound(
        tester,
        find.byType(EditExerciseRecordModal),
      );
      await _enterField(tester, 'Weight', '82.50');
      await _dismissKeyboardAndTap(tester, find.text('UPDATE EXERCISE RECORD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(EditExerciseRecordModal),
      );
      await harness.pumpUntilFound(tester, find.textContaining('82.50 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      // Second record prefills from latest (82.50) + delete older record from history
      await tester.tap(find.byKey(const ValueKey('exercise-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      expect(_weightFieldText(tester), '82.50');
      await _enterField(tester, 'Weight', '90.00');
      await _dismissKeyboardAndTap(tester, find.text('CREATE EXERCISE RECORD'));
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateExerciseRecordModal),
      );
      await harness.pumpUntilFound(tester, find.textContaining('90.00 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      // Switch from chart view to list view to delete the older record from history
      final listViewToggle = find.byIcon(Icons.list);
      await tester.ensureVisible(listViewToggle);
      await tester.tap(listViewToggle);
      await tester.pump(const Duration(milliseconds: 500));

      var db = await DatabaseHelper().db;
      final olderRows = await db.query(
        ExerciseRecord.table,
        columns: ['id'],
        where: 'weight = ?',
        whereArgs: [82500],
        limit: 1,
      );
      expect(olderRows, hasLength(1));
      final olderId = olderRows.single['id'] as int;
      final olderDeleteFinder = find.byKey(
        ValueKey('exercise-record-delete-$olderId'),
      );
      await harness.pumpUntilFound(tester, olderDeleteFinder);
      await tester.ensureVisible(olderDeleteFinder);
      await tester.tap(olderDeleteFinder);
      await harness.pumpUntilFound(tester, find.text('DELETE EXERCISE RECORD'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DELETE').last);
      await harness.pumpUntilAbsent(tester, olderDeleteFinder);
      await tester.pump(const Duration(milliseconds: 500));

      // 3. Cardio Goals Tab — Empty state, guarded Create & Edit, Complete Goal
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('exercise-goals-type-toggle')),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-goals-type-toggle')),
          matching: find.text('Cardio'),
        ),
      );
      await harness.pumpUntilFound(tester, find.text('No active cardio goal'));
      expect(
        find.descendant(
          of: find.byType(EmptyActiveCardioGoalCard),
          matching: find.byType(AppIllustration),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Dirty-close guard on CreateCardioGoalModal
      await tester.tap(find.byKey(const ValueKey('cardio-goal-add-fab')));
      await harness.pumpUntilFound(tester, find.byType(CreateCardioGoalModal));
      await _enterByKey(
        tester,
        const ValueKey('cardio-goal-name-input'),
        'Temp 5K',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await _tapCloseInModal(tester, find.byType(CreateCardioGoalModal));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(tester, find.byType(CreateCardioGoalModal));
      await tester.pump(const Duration(milliseconds: 400));

      // Create Cardio Goal
      await tester.tap(
        find.byKey(const ValueKey('cardio-goal-set-active-button')),
      );
      await harness.pumpUntilFound(tester, find.byType(CreateCardioGoalModal));
      await _selectFirstDropdownItem(
        tester,
        harness,
        dropdownKey: const ValueKey('cardio-goal-exercise-dropdown'),
        within: find.byType(CreateCardioGoalModal),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('cardio-goal-mode-toggle')),
          matching: find.text('Units'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _enterByKey(
        tester,
        const ValueKey('cardio-goal-quantity-input'),
        '5000',
      );
      await _enterByKey(
        tester,
        const ValueKey('cardio-goal-name-input'),
        '5K Run Target',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('cardio-goal-submit-button')),
      );
      await harness.pumpUntilAbsent(tester, find.byType(CreateCardioGoalModal));
      await harness.pumpUntilFound(tester, find.text('5K Run Target'));
      expect(
        find.descendant(
          of: find.byType(ActiveCardioGoalCard),
          matching: find.byType(ProgressStatusBadge),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Edit Cardio Goal + Complete Goal
      await tester.tap(
        find.byKey(const ValueKey('active-cardio-goal-edit-btn')),
      );
      await harness.pumpUntilFound(tester, find.byType(EditCardioGoalModal));
      await _enterByKey(
        tester,
        const ValueKey('cardio-goal-quantity-input'),
        '6000',
      );
      await _enterByKey(
        tester,
        const ValueKey('cardio-goal-name-input'),
        '6K Run Target',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('cardio-goal-submit-button')),
      );
      await harness.pumpUntilAbsent(tester, find.byType(EditCardioGoalModal));
      await harness.pumpUntilFound(tester, find.text('6K Run Target'));
      await tester.pump(const Duration(milliseconds: 500));

      final completeBtn = find.byKey(
        const ValueKey('active-cardio-goal-complete-btn'),
      );
      await tester.ensureVisible(completeBtn);
      await tester.tap(completeBtn);
      await harness.pumpUntilFound(tester, find.text('COMPLETE CARDIO GOAL'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('COMPLETE'));
      await harness.pumpUntilFound(tester, find.text('No active cardio goal'));
      expect(find.text('6K Run Target'), findsAtLeastNWidgets(1));
      await tester.pump(const Duration(milliseconds: 500));

      // 4. Exercise Progress Screen — Latest card & ExerciseProgressRecordCard navigation
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'exercise-progress',
        page: find.textContaining('Exercise Progress'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('latest-exercise-progress-card')),
      );
      await harness.pumpUntilFound(tester, find.textContaining('90.00 KG'));
      expect(find.byType(ExerciseProgressRecordCard), findsAtLeastNWidgets(1));
      expect(
        find.descendant(
          of: find.byType(ExerciseProgressRecordCard).first,
          matching: find.byIcon(Icons.arrow_forward_ios),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      final progressCard = find.byType(ExerciseProgressRecordCard).first;
      await tester.ensureVisible(progressCard);
      await tester.tap(progressCard);
      await harness.pumpUntilFound(tester, find.textContaining('RECORDS'));
      await harness.pumpUntilFound(tester, find.textContaining('90.00 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('Exercise Progress'),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // 5. Restart preserving data and verify SQLite persistence
      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      db = await DatabaseHelper().db;
      expect(
        await _countWhere(db, StrengthGoal.table, 'name = ?', [
          '110kg Bench Goal',
        ]),
        1,
      );
      expect(
        await _countWhere(db, CardioGoal.table, 'name = ? AND status = ?', [
          '6K Run Target',
          'completed',
        ]),
        1,
      );
      expect(
        await _countWhere(db, ExerciseRecord.table, 'weight = ?', [90000]),
        1,
      );
      expect(await _count(db, ExerciseRecord.table), 1);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _selectFirstDropdownItem(
  WidgetTester tester,
  DeviceTestHarness harness, {
  required Key dropdownKey,
  required Finder within,
}) async {
  final dropdownFinder = find.descendant(
    of: within,
    matching: find.byKey(dropdownKey),
  );
  await harness.pumpUntilFound(tester, dropdownFinder);

  final deadline = DateTime.now().add(const Duration(seconds: 30));
  AppDropdown<int>? dropdownWidget;
  while (DateTime.now().isBefore(deadline)) {
    final candidate = tester.widget<AppDropdown<int>>(dropdownFinder);
    if (candidate.items.isNotEmpty) {
      dropdownWidget = candidate;
      break;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (dropdownWidget == null) {
    throw TestFailure('Timed out waiting for items in $dropdownKey');
  }

  final firstLabel = dropdownWidget.labelBuilder(dropdownWidget.items.first);
  await tester.ensureVisible(dropdownFinder);
  await tester.tap(dropdownFinder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(firstLabel).last);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _enterByKey(WidgetTester tester, Key key, String value) async {
  final field = find.descendant(
    of: find.byKey(key),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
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

String _weightFieldText(WidgetTester tester) {
  final field = tester.widget<TextFormField>(
    find.widgetWithText(TextFormField, 'Weight'),
  );
  return field.controller?.text ?? '';
}

Future<void> _tapCloseInModal(WidgetTester tester, Finder modalFinder) async {
  await tester.tap(
    find.descendant(of: modalFinder, matching: find.byIcon(Icons.close)),
  );
  await tester.pump();
}

Future<void> _dismissKeyboardAndTap(WidgetTester tester, Finder target) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
}

Future<int> _count(Database db, String table) async {
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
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
