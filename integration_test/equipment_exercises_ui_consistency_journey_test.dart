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
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_goal/create_cardio_goal_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/create_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/edit_equipment_modal.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'walks through Phase 2 equipment and exercises UI consistency flows',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Phase 2 Demo',
        preloadWorkouts: false,
      );

      // 1. Open Equipment list via Quick Actions & test collapsible filters
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'equipments',
        page: find.textContaining('Equipment'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byKey(const ValueKey('equipment-filters-toggle')));
      await harness.pumpUntilFound(tester, find.byType(CreatedByCheckbox));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(CreatedByCheckbox));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(AppSearchButton));
      await tester.pump(const Duration(milliseconds: 500));

      final clearEquipmentFilters = find.text('Clear');
      await harness.pumpUntilFound(tester, clearEquipmentFilters);
      await tester.tap(clearEquipmentFilters);
      await tester.pump(const Duration(milliseconds: 500));

      // 2. Guarded CreateEquipmentModal: dirty close prompts discard confirmation
      await tester.tap(find.byKey(const ValueKey('equipment-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateEquipmentModal));
      await _enterField(tester, 'Name', 'Temp Kettlebell');
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byIcon(Icons.close));
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(tester, find.byType(CreateEquipmentModal));
      await tester.pump(const Duration(milliseconds: 400));

      // 3. Create Equipment, open detail, and edit it
      await tester.tap(find.byKey(const ValueKey('equipment-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateEquipmentModal));
      await _enterField(tester, 'Name', 'A1 Swiss Bar');
      await _chooseDropdown<EquipmentRarity>(
        tester,
        'Rare',
        within: find.byType(CreateEquipmentModal),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CREATE EQUIPMENT'));
      await harness.pumpUntilAbsent(tester, find.byType(CreateEquipmentModal));
      await harness.pumpUntilFound(tester, find.text('A1 Swiss Bar'));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('A1 Swiss Bar').first);
      await harness.pumpUntilFound(tester, find.textContaining('A1 SWISS BAR'));
      expect(find.text('Rare'), findsOneWidget);
      expect(find.text('Exercises: 0', findRichText: true), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));

      final editEquipment = find.text('EDIT');
      await tester.scrollUntilVisible(
        editEquipment,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(editEquipment);
      await harness.pumpUntilFound(tester, find.byType(EditEquipmentModal));
      await _enterField(tester, 'Name', 'A1 Cambered Bar');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('UPDATE EQUIPMENT'));
      await harness.pumpUntilAbsent(tester, find.byType(EditEquipmentModal));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('A1 CAMBERED BAR'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 4. Return Home, open Exercises & toggle collapsible filters
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('A1 Cambered Bar'));
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'exercises',
        page: find.textContaining('Exercises'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final strengthFiltersToggle = find.byKey(
        const ValueKey('common-search-filters-toggle'),
      );
      await tester.tap(strengthFiltersToggle);
      await harness.pumpUntilFound(tester, find.text('All Difficulties'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(strengthFiltersToggle);
      await harness.pumpUntilAbsent(tester, find.text('All Difficulties'));
      await tester.pump(const Duration(milliseconds: 300));

      // 5. Full-screen ExerciseEditScreen draft autosave, Back guard, & resume
      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await _enterField(tester, 'Name', 'A1 Draft Row');
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('draft-form-dirty-cue')),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('Unsaved changes'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await harness.pumpUntilFound(tester, find.byType(UnpublishedEditors));
      await harness.pumpUntilFound(tester, find.text('RESUME A1 DRAFT ROW'));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('RESUME A1 DRAFT ROW'));
      await harness.pumpUntilFound(tester, find.text('A1 Draft Row'));
      await _chooseDropdown<MuscleGroup>(
        tester,
        'Pull',
        within: find.byType(ExerciseEditScreen),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await harness.pumpUntilFound(tester, find.textContaining('A1 DRAFT ROW'));
      await tester.pump(const Duration(milliseconds: 500));

      // 6. Edit exercise, duplicate it, and verify single-pop delete
      final editExercise = find.text('EDIT');
      await tester.ensureVisible(editExercise);
      await tester.tap(editExercise);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await _enterField(tester, 'Name', 'A1 Pendlay Row');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('A1 PENDLAY ROW'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final duplicateButton = find.byKey(
        const ValueKey('exercise-duplicate-button'),
      );
      await tester.ensureVisible(duplicateButton);
      await tester.tap(duplicateButton);
      await harness.pumpUntilFound(tester, find.text('Duplicate Exercise'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DUPLICATE').last);
      await harness.pumpUntilFound(
        tester,
        find.textContaining('(DUPLICATED) A1 PENDLAY ROW'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final deleteDuplicate = find.text('DELETE');
      await tester.ensureVisible(deleteDuplicate);
      await tester.tap(deleteDuplicate);
      await harness.pumpUntilFound(tester, find.text('DELETE EXERCISE'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('DELETE').last);
      await harness.pumpUntilAbsent(
        tester,
        find.textContaining('(DUPLICATED) A1 PENDLAY ROW'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('exercise-search-type-toggle')),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 7. Switch to Cardio, toggle filters, create Cardio & open Create Goal
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-search-type-toggle')),
          matching: find.text('Cardio'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final cardioFiltersToggle = find.byKey(
        const ValueKey('cardio-search-filters-toggle'),
      );
      await harness.pumpUntilFound(tester, cardioFiltersToggle);
      await tester.tap(cardioFiltersToggle);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('cardio-search-mode-dropdown')),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(cardioFiltersToggle);
      await harness.pumpUntilAbsent(
        tester,
        find.byKey(const ValueKey('cardio-search-mode-dropdown')),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('exercise-form-cardio-unit')),
      );
      await _enterField(tester, 'Name', 'A1 Air Bike');
      final unitField = find.byKey(const ValueKey('exercise-form-cardio-unit'));
      await tester.ensureVisible(unitField);
      await tester.enterText(unitField, 'km');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await harness.pumpUntilFound(tester, find.textContaining('A1 AIR BIKE'));
      expect(find.text('LOG PROGRESS'), findsNothing);
      expect(
        find.byKey(const ValueKey('exercise-create-goal-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('exercise-duplicate-button')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(
        find.byKey(const ValueKey('exercise-create-goal-button')),
      );
      await harness.pumpUntilFound(tester, find.byType(CreateCardioGoalModal));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byIcon(Icons.close));
      await harness.pumpUntilAbsent(tester, find.byType(CreateCardioGoalModal));
      await tester.pump(const Duration(milliseconds: 400));

      // 8. Restart preserving data and verify SQLite state
      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      final db = await DatabaseHelper().db;
      expect(
        await _countWhere(db, Equipment.table, 'name = ?', ['A1 Cambered Bar']),
        1,
      );
      expect(
        await _countWhere(db, Exercise.table, 'name = ?', ['A1 Pendlay Row']),
        1,
      );
      expect(
        await _countWhere(db, Exercise.table, 'name = ?', ['A1 Air Bike']),
        1,
      );
      expect(
        await _countWhere(db, Exercise.table, 'name = ?', [
          '(Duplicated) A1 Pendlay Row',
        ]),
        0,
      );
      expect(await _count(db, EditorDraft.table), 0);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _chooseDropdown<T>(
  WidgetTester tester,
  String label, {
  Finder? within,
}) async {
  final baseFinder = find.byWidgetPredicate(
    (widget) => widget is DropdownButtonFormField<T?>,
  );
  final dropdown =
      (within != null
              ? find.descendant(of: within, matching: baseFinder)
              : baseFinder)
          .first;
  await tester.ensureVisible(dropdown);
  await tester.tap(dropdown);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(label).last);
  await tester.pump(const Duration(milliseconds: 300));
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
