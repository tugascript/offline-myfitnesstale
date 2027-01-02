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
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/foods_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goal_edit_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goals_screen.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_day_group_card.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_edit_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipes_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/plan_block_overview.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/create_workout_record_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/workout_record_duration_card.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'verifies form card sections, flat borderless styling, no card-in-card nesting, saves exercise/food/recipe/macro goal, and inspects workout/plan/record editor UI',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);

      // 1. Onboarding — Settings, Profile, Initial Data
      await harness.pumpUntilFound(tester, find.text('Welcome'));
      _expectFormSection(tester, 'Settings', Icons.settings);
      _expectFormSection(tester, 'Profile', Icons.person_outline);
      _expectFormSection(tester, 'Initial Data', Icons.inventory_2_outlined);
      _expectNoNestedAppCards(tester);
      expect(tester.takeException(), isNull);

      await harness.onboard(
        tester,
        name: 'Form Cards Demo',
        preloadWorkouts: true,
      );

      final db = await DatabaseHelper().db;

      // 2. Exercise Create — Basics, Targeting & Progression, Cardio Tracking, Equipment
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'exercises',
        page: find.byKey(const ValueKey('exercise-add')),
      );
      await tester.tap(find.byKey(const ValueKey('exercise-add')));
      await harness.pumpUntilFound(tester, find.byType(ExerciseEditScreen));
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Basics', Icons.tune);
      _expectFormSection(
        tester,
        'Targeting & Progression',
        Icons.track_changes,
      );
      _expectNoNestedAppCards(tester, within: find.byType(ExerciseEditScreen));

      // Switch to Cardio and verify Cardio Tracking section
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-form-type-toggle')),
          matching: find.text('Cardio'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      _expectFormSection(tester, 'Cardio Tracking', Icons.directions_run);

      // Switch back to Strength, fill and save to verify setState refactor
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('exercise-form-type-toggle')),
          matching: find.text('Strength'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await _enterField(tester, 'Name', 'Cards Test Row');
      await _enterField(tester, 'Description', 'Verifies no wasted setState');
      await _chooseDropdown<MuscleGroup>(
        tester,
        'Pull',
        within: find.byType(ExerciseEditScreen),
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(
        tester,
        find.textContaining('CARDS TEST ROW'),
      );
      final savedExercises = await db.query(
        Exercise.table,
        where: 'name = ?',
        whereArgs: ['Cards Test Row'],
      );
      expect(savedExercises, hasLength(1));
      expect(
        savedExercises.first['description'],
        'Verifies no wasted setState',
      );
      expect(tester.takeException(), isNull);

      await _goHome(harness, tester);

      // 3. Food Create — Basics, Nutrition per Serving, Micronutrients (flat, not nested), Portions
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'food',
        page: find.byType(FoodsScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('foods-add-fab')),
      );
      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await harness.pumpUntilFound(tester, find.byType(FoodEditScreen));
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Basics', Icons.restaurant);
      _expectFormSection(
        tester,
        'Nutrition per Serving',
        Icons.pie_chart_outline,
      );
      _expectFormSection(
        tester,
        'Micronutrients',
        Icons.science_outlined,
        wrapInCard: false,
      );
      _expectFormSection(tester, 'Portions', Icons.scale_outlined);
      _expectNoNestedAppCards(tester, within: find.byType(FoodEditScreen));

      await _enterByKey(
        tester,
        const ValueKey('food-form-name-input'),
        'Cards Test Oats',
      );
      await _enterByKey(
        tester,
        const ValueKey('food-form-calories-input'),
        '350',
      );
      await _enterByKey(
        tester,
        const ValueKey('food-form-protein-input'),
        '12',
      );
      // Expand micronutrients and enter a value to verify cached count badge update
      final microsHeader = find.byKey(
        const ValueKey('food-form-micros-section'),
      );
      await tester.ensureVisible(microsHeader);
      await tester.tap(microsHeader);
      await tester.pump(const Duration(milliseconds: 350));
      await _enterByKey(
        tester,
        const ValueKey('food-form-micro-calcium_mg'),
        '50',
      );
      await tester.pump();
      expect(find.text('1 added'), findsOneWidget);

      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(FoodDetailsScreen));
      final savedFoods = await db.query(
        Food.table,
        where: 'name = ?',
        whereArgs: ['Cards Test Oats'],
      );
      expect(savedFoods, hasLength(1));
      expect(savedFoods.first['calories_base'], 350);
      expect(savedFoods.first['protein_base'], 12);
      expect(tester.takeException(), isNull);

      await _goHome(harness, tester);

      // 4. Recipe Create — Details, Ingredients
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'recipe',
        page: find.byType(RecipesScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('recipes-add-fab')),
      );
      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await harness.pumpUntilFound(tester, find.byType(RecipeEditScreen));
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Details', Icons.menu_book_outlined);
      _expectFormSection(tester, 'Ingredients', Icons.kitchen_outlined);
      _expectNoNestedAppCards(tester, within: find.byType(RecipeEditScreen));

      await _enterByKey(
        tester,
        const ValueKey('recipe-form-name-input'),
        'Cards Test Bowl',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('recipe-form-add-item-btn')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(RecipeDetailsScreen));
      expect(
        await _countWhere(db, Recipe.table, 'name = ?', ['Cards Test Bowl']),
        1,
      );
      expect(tester.takeException(), isNull);

      await _goHome(harness, tester);

      // 5. Macro Goal Create — Goal Settings, Daily Targets (Flat Week), Weekly Schedule (Calorie Cycling)
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'macro-goals',
        page: find.byType(MacroGoalsScreen),
      );
      await harness.pumpUntilFound(tester, find.text('CREATE A MACRO GOAL'));
      await tester.tap(find.text('CREATE A MACRO GOAL'));
      await harness.pumpUntilFound(tester, find.byType(MacroGoalEditScreen));
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Goal Settings', Icons.flag_outlined);
      _expectFormSection(tester, 'Daily Targets', Icons.track_changes);
      _expectNoNestedAppCards(tester, within: find.byType(MacroGoalEditScreen));

      // Switch to Calorie Cycling and verify Weekly Schedule + flat borderless day group cards
      final cyclingToggle = find.byKey(
        const ValueKey('macro-goal-type-cycling'),
      );
      await tester.ensureVisible(cyclingToggle);
      await tester.tap(cyclingToggle);
      await tester.pump(const Duration(milliseconds: 300));
      _expectFormSection(
        tester,
        'Weekly Schedule',
        Icons.calendar_view_week,
        wrapInCard: false,
      );
      final dayGroupCards = find.descendant(
        of: find.byType(MacroGoalDayGroupCard),
        matching: find.byType(AppCard),
      );
      expect(dayGroupCards, findsWidgets);
      for (final cardFinder in [
        for (var i = 0; i < dayGroupCards.evaluate().length; i++)
          dayGroupCards.at(i),
      ]) {
        _expectFlatBorderlessCard(tester, cardFinder);
      }
      _expectNoNestedAppCards(tester, within: find.byType(MacroGoalEditScreen));

      // Switch back to Flat Week and save
      final flatToggle = find.byKey(const ValueKey('macro-goal-type-flat'));
      await tester.ensureVisible(flatToggle);
      await tester.tap(flatToggle);
      await tester.pump(const Duration(milliseconds: 250));
      await _enterByKey(
        tester,
        const ValueKey('macro-goal-name-input'),
        'Cards Test Goal',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(MacroGoalsScreen));
      expect(
        await _countWhere(db, WeekMacroGoal.table, 'name = ?', [
          'Cards Test Goal',
        ]),
        1,
      );
      expect(tester.takeException(), isNull);

      await _goHome(harness, tester);

      // 6. Workout Editor — EditorWorkspace header & EntityHeaderEditCard
      await harness.openQuickAction(
        tester,
        category: 'training',
        destination: 'workouts',
        page: find.byKey(const ValueKey('workout-add')),
      );
      await tester.tap(find.byKey(const ValueKey('workout-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT'));
      await _enterField(tester, 'Name', 'Cards Test Workout');
      await tester.tap(find.text('CREATE WORKOUT'));
      await harness.pumpUntilFound(tester, find.text('ADD EXERCISE'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const ValueKey('editor_section_header')), findsOne);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('editor_section_header')),
          matching: find.byType(AppFormSectionHeader),
        ),
        findsOneWidget,
      );

      // Open EntityHeaderEditCard via header edit icon
      final headerEditButton = find.byTooltip('Edit workout details');
      expect(headerEditButton, findsOneWidget);
      await tester.tap(headerEditButton);
      await harness.pumpUntilFound(tester, find.byType(EntityHeaderEditCard));
      _expectFlatBorderlessCard(
        tester,
        find.descendant(
          of: find.byType(EntityHeaderEditCard),
          matching: find.byType(AppCard),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(EntityHeaderEditCard),
          matching: find.byIcon(Icons.edit_note),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(EntityHeaderEditCard),
          matching: find.text('Details'),
        ),
        findsOneWidget,
      );
      _expectNoNestedAppCards(tester, within: find.byType(EditorWorkspace));
      await tester.tap(find.byTooltip('Close editor'));
      await harness.pumpUntilAbsent(tester, find.byType(EntityHeaderEditCard));
      expect(tester.takeException(), isNull);

      await _goHome(harness, tester);

      // 7. Workout Plan Editor — PlanBlockOverview (Block Settings + Weekly Schedule)
      await harness.selectBottomNavigation(tester, 'Plan');
      await harness.pumpUntilFound(tester, find.text('No Active Workout Plan'));
      await tester.tap(find.byKey(const ValueKey('current-plan-browse-plans')));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('workout-plan-add')),
      );
      await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WORKOUT PLAN'));
      await _enterField(tester, 'Name', 'Cards Test Plan');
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
      await harness.pumpUntilFound(tester, find.byType(PlanBlockOverview));
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Block Settings', Icons.tune);
      expect(
        find.descendant(
          of: find.byType(PlanBlockOverview),
          matching: find.byIcon(Icons.calendar_month),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PlanBlockOverview),
          matching: find.text('Weekly Schedule'),
        ),
        findsOneWidget,
      );
      _expectNoNestedAppCards(tester, within: find.byType(PlanBlockOverview));
      expect(tester.takeException(), isNull);

      // 8. Workout Record Logging — Session Time & Set/Block AppFormSection cards
      final preloadedWorkouts = await db.query(
        Workout.table,
        columns: ['id', 'version'],
        where: 'editor_type != ?',
        whereArgs: [EditorType.cardio.value],
        limit: 1,
      );
      expect(preloadedWorkouts, isNotEmpty);
      final workoutId = preloadedWorkouts.first['id'] as int;
      final workoutVersion = preloadedWorkouts.first['version'] as int;

      harness.router.push(
        '/workouts/$workoutId/history/$workoutVersion/records/create',
      );
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateWorkoutRecordScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.byType(WorkoutRecordDurationCard),
      );
      await tester.pump(const Duration(milliseconds: 300));

      _expectFormSection(tester, 'Session Time', Icons.schedule);
      final setSectionFinder = find.descendant(
        of: find.byType(CreateWorkoutRecordScreen),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is AppFormSection &&
              widget.icon == Icons.fitness_center &&
              widget.title.startsWith('Sets '),
        ),
      );
      expect(setSectionFinder, findsWidgets);
      _expectFlatBorderlessCard(
        tester,
        find
            .descendant(
              of: setSectionFinder.first,
              matching: find.byType(AppCard),
            )
            .first,
      );
      _expectNoNestedAppCards(
        tester,
        within: find.byType(CreateWorkoutRecordScreen),
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _goHome(DeviceTestHarness harness, WidgetTester tester) async {
  harness.router.go('/');
  await tester.pump();
  await harness.waitForHomeReady(tester, userName: 'Form Cards Demo');
}

void _expectFormSection(
  WidgetTester tester,
  String title,
  IconData icon, {
  bool wrapInCard = true,
}) {
  final sectionFinder = find.byWidgetPredicate(
    (widget) => widget is AppFormSection && widget.title == title,
  );
  expect(sectionFinder, findsOneWidget);

  final section = tester.widget<AppFormSection>(sectionFinder);
  expect(section.icon, icon);
  expect(section.wrapInCard, wrapInCard);

  final headerFinder = find.descendant(
    of: sectionFinder,
    matching: find.byType(AppFormSectionHeader),
  );
  expect(headerFinder, findsOneWidget);

  if (wrapInCard) {
    _expectFlatBorderlessCard(
      tester,
      find.descendant(of: sectionFinder, matching: find.byType(AppCard)).first,
    );
  }
}

void _expectFlatBorderlessCard(WidgetTester tester, Finder appCardFinder) {
  final card = tester.widget<AppCard>(appCardFinder);
  expect(card.borderColor, isNull);
  final materialCardFinder = find.descendant(
    of: appCardFinder,
    matching: find.byType(Card),
  );
  final materialCard = tester.widget<Card>(materialCardFinder);
  final cardElement = tester.element(materialCardFinder);
  final effectiveElevation =
      materialCard.elevation ?? CardTheme.of(cardElement).elevation;
  expect(effectiveElevation, 0);
  expect(materialCard.shape, isA<BeveledRectangleBorder>());
  expect((materialCard.shape! as BeveledRectangleBorder).side, BorderSide.none);
}

void _expectNoNestedAppCards(WidgetTester tester, {Finder? within}) {
  final scopeElement = within == null ? null : tester.element(within.first);
  final allCards = within == null
      ? find.byType(AppCard, skipOffstage: true)
      : find.descendant(
          of: within,
          matching: find.byType(AppCard, skipOffstage: false),
        );
  expect(allCards, findsWidgets);
  for (final element in allCards.evaluate()) {
    element.visitAncestorElements((ancestor) {
      if (identical(ancestor, scopeElement)) {
        return false;
      }
      expect(
        ancestor.widget is AppCard,
        isFalse,
        reason: 'Found nested AppCard inside another AppCard',
      );
      return true;
    });
  }
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, value);
  await tester.pump();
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

Future<void> _chooseDropdown<T>(
  WidgetTester tester,
  String optionLabel, {
  required Finder within,
}) async {
  final dropdown = find.descendant(
    of: within,
    matching: find.byType(AppDropdown<T>),
  );
  await tester.ensureVisible(dropdown.first);
  await tester.tap(dropdown.first);
  await tester.pump(const Duration(milliseconds: 350));
  final option = find.text(optionLabel).last;
  await tester.ensureVisible(option);
  await tester.tap(option);
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _dismissKeyboardAndTap(WidgetTester tester, Finder target) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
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
