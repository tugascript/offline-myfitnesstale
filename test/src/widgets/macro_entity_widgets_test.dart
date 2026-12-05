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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_form_widget.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/active_macro_goal.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/responsive_fields.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_details_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_details_widget.dart';

void main() {
  final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);

  Future<void> pumpNarrow(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(padding: const EdgeInsets.all(16), child: widget),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('food nutrition fits at 320px and 200% text', (tester) async {
    await pumpNarrow(
      tester,
      FoodDetailsWidget(
        sizes: sizes,
        onToggleFavorite: () {},
        food: const FoodDto(
          id: 1,
          name: 'Fortified rolled oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 50,
          caloriesBase: 200,
          proteinBase: 5,
          carbsBase: 30,
          fatBase: 4,
          sodiumBase: 10,
          isFavorite: true,
          createdBy: CreatedBy.user,
        ),
      ),
    );
    expect(find.text('Sodium: 10mg'), findsOneWidget);
    expect(
      find.text('No portions defined. Serving size: 50g.'),
      findsOneWidget,
    );
  });

  testWidgets('food editor submits a full input and preserves hidden values', (
    tester,
  ) async {
    FoodInput? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FoodFormWidget(
              sizes: sizes,
              initialFood: const FoodDto(
                id: 1,
                name: 'Oats',
                brand: 'Mill',
                barcode: '123',
                category: FoodCategory.grainsAndCereals,
                servingSizeBaseGrams: 50,
                caloriesBase: 200,
                proteinBase: 5,
                carbsBase: 30,
                fatBase: 4,
                sodiumBase: 10,
                micros: Micronutrients(potassiumMg: 100),
                isFavorite: true,
                createdBy: CreatedBy.user,
              ),
              onSubmit: (input) => submitted = input,
            ),
          ),
        ),
      ),
    );
    final button = find.byKey(const ValueKey('food-form-save-btn'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(submitted, isNotNull);
    expect(submitted!.barcode.value, '123');
    expect(submitted!.micros.value?.potassiumMg, 100);
    expect(submitted!.isFavorite, isTrue);
    expect(submitted!.sodiumBase.value, 10);
    expect(submitted!.servingSizeBaseGrams, 50);
  });

  testWidgets(
    'food editor expands micronutrients, submits entered values, and clears to null when emptied',
    (tester) async {
      FoodInput? submitted;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FoodFormWidget(
                sizes: sizes,
                initialFood: const FoodDto(
                  id: 1,
                  name: 'Oats',
                  category: FoodCategory.grainsAndCereals,
                  servingSizeBaseGrams: 50,
                  caloriesBase: 200,
                  proteinBase: 5,
                  carbsBase: 30,
                  fatBase: 4,
                  micros: Micronutrients(potassiumMg: 100),
                  isFavorite: false,
                  createdBy: CreatedBy.user,
                ),
                onSubmit: (input) => submitted = input,
              ),
            ),
          ),
        ),
      );

      final microsSection = find.byKey(
        const ValueKey('food-form-micros-section'),
      );
      await tester.ensureVisible(microsSection);
      await tester.tap(microsSection);
      await tester.pumpAndSettle();

      final magnesiumField = find.byKey(
        const ValueKey('food-form-micro-magnesium_mg'),
      );
      await tester.ensureVisible(magnesiumField);
      await tester.enterText(magnesiumField, '45');

      final vitB12Field = find.byKey(
        const ValueKey('food-form-micro-vitamin_b12_mcg'),
      );
      await tester.ensureVisible(vitB12Field);
      await tester.enterText(vitB12Field, '2');

      final button = find.byKey(const ValueKey('food-form-save-btn'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(submitted?.micros.value?.potassiumMg, 100);
      expect(submitted?.micros.value?.magnesiumMg, 45);
      expect(submitted?.micros.value?.vitaminB12Mcg, 2);

      // Clear all micronutrient fields and verify micros becomes null.
      for (final key in ['potassium_mg', 'magnesium_mg', 'vitamin_b12_mcg']) {
        final field = find.byKey(ValueKey('food-form-micro-$key'));
        await tester.ensureVisible(field);
        await tester.enterText(field, '');
      }

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(submitted?.micros.value, isNull);
    },
  );

  testWidgets(
    'food details displays expanding micronutrients only when populated and fits at 320px and 200% text',
    (tester) async {
      await pumpNarrow(
        tester,
        FoodDetailsWidget(
          sizes: sizes,
          onToggleFavorite: () {},
          food: const FoodDto(
            id: 2,
            name: 'Spinach',
            category: FoodCategory.vegetables,
            servingSizeBaseGrams: 100,
            caloriesBase: 23,
            proteinBase: 3,
            carbsBase: 4,
            fatBase: 0,
            micros: Micronutrients(
              potassiumMg: 558,
              ironMg: 3,
              vitaminKMcg: 483,
            ),
            isFavorite: false,
            createdBy: CreatedBy.user,
          ),
        ),
      );

      final microsSection = find.byKey(
        const ValueKey('food-details-micros-section'),
      );
      expect(microsSection, findsOneWidget);
      expect(find.text('3 nutrients'), findsOneWidget);

      await tester.ensureVisible(microsSection);
      await tester.tap(microsSection);
      await tester.pumpAndSettle();

      expect(find.text('Potassium'), findsOneWidget);
      expect(find.text('558 mg'), findsOneWidget);
      expect(find.text('Iron'), findsOneWidget);
      expect(find.text('3 mg'), findsOneWidget);
      expect(find.text('Vitamin K'), findsOneWidget);
      expect(find.text('483 mcg'), findsOneWidget);
      expect(find.text('Calcium'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('recipe nutrition fits at 320px and 200% text', (tester) async {
    await pumpNarrow(
      tester,
      RecipeDetailsWidget(
        sizes: sizes,
        recipe: const RecipeDto(
          id: 1,
          name: 'Porridge',
          servingsYield: 2,
          servingCalories: 200,
          servingProtein: 5,
          servingCarbs: 30,
          servingFat: 4,
          createdBy: CreatedBy.user,
        ),
      ),
    );
    expect(find.text('Nutrition Per Serving'), findsOneWidget);
  });

  testWidgets('active macro goal fits at 320px and 200% text', (tester) async {
    await pumpNarrow(
      tester,
      ActiveMacroGoal(
        sizes: sizes,
        activeGoal: const MacroGoalDto(
          id: 1,
          name: 'Daily target',
          targetCalories: 2000,
          targetProtein: 100,
          targetCarbs: 200,
          targetFat: 60,
          targetWaterIntakeMl: 2500,
          isActive: true,
          phase: WeightGoalPhase.maintain,
        ),
      ),
    );
    expect(find.text('Active Macro Target'), findsOneWidget);
  });

  testWidgets('active calorie cycling goal fits at 320px and 200% text', (
    tester,
  ) async {
    await pumpNarrow(
      tester,
      ActiveMacroGoal(
        sizes: sizes,
        activeGoal: const MacroGoalDto(
          id: 2,
          name: 'Weekend Refeed',
          targetCalories: 2000,
          targetProtein: 160,
          targetCarbs: 193,
          targetFat: 63,
          targetWaterIntakeMl: 2500,
          totalTargetCalories: 14000,
          goalType: MacroGoalType.calorieCycling,
          days: [
            DayMacroGoalDto(
              id: 1,
              weekMacroGoalId: 2,
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              name: 'Weekdays',
              targetCalories: 1800,
              targetProtein: 160,
              targetCarbs: 150,
              targetFat: 60,
            ),
            DayMacroGoalDto(
              id: 2,
              weekMacroGoalId: 2,
              days: [DayOfWeek.saturday, DayOfWeek.sunday],
              name: 'Weekend Cheat',
              targetCalories: 2500,
              targetProtein: 160,
              targetCarbs: 300,
              targetFat: 70,
            ),
          ],
          isActive: true,
          phase: WeightGoalPhase.cut,
        ),
      ),
    );
    expect(find.textContaining('Calorie Cycling'), findsOneWidget);
    expect(find.text('Mon, Tue, Wed, Thu, Fri'), findsOneWidget);
    expect(find.text('Sat, Sun'), findsOneWidget);
  });

  testWidgets('food editor adds, edits, and removes portions with close icon', (
    tester,
  ) async {
    FoodInput? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FoodFormWidget(
              sizes: sizes,
              initialFood: const FoodDto(
                id: 1,
                name: 'Oats',
                category: FoodCategory.grainsAndCereals,
                servingSizeBaseGrams: 50,
                caloriesBase: 200,
                proteinBase: 5,
                carbsBase: 30,
                fatBase: 4,
                isFavorite: false,
                createdBy: CreatedBy.user,
                portions: [
                  FoodPortionDto(
                    id: 1,
                    foodId: 1,
                    portionName: '1 cup',
                    gramWeight: 80,
                  ),
                ],
              ),
              onSubmit: (input) => submitted = input,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.remove_circle_outline), findsNothing);
    expect(find.byIcon(Icons.close), findsOneWidget);

    final addButton = find.byKey(const ValueKey('food-form-add-portion-btn'));
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pump();

    expect(find.byIcon(Icons.close), findsNWidgets(2));

    // Remove the first portion ("1 cup").
    final removeFirst = find.byKey(
      const ValueKey('food-form-remove-portion-0'),
    );
    await tester.ensureVisible(removeFirst);
    await tester.tap(removeFirst);
    await tester.pump();

    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.text('1 cup'), findsNothing);
    expect(find.text('Serving'), findsOneWidget);
    expect(find.text('50'), findsNWidgets(2));

    final saveButton = find.byKey(const ValueKey('food-form-save-btn'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pump();

    expect(submitted, isNotNull);
    expect(submitted!.portions.length, 1);
    expect(submitted!.portions.first.portionName, 'Serving');
    expect(submitted!.portions.first.gramWeight, 50);
  });

  testWidgets(
    'ResponsiveFields keeps fields and trailing inline on standard width',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ResponsiveFields(
                sizes: sizes,
                trailing: Padding(
                  padding: EdgeInsets.symmetric(horizontal: sizes.thirdPadding),
                  child: const Icon(Icons.close),
                ),
                children: const [
                  TextField(key: ValueKey('field-1')),
                  TextField(key: ValueKey('field-2')),
                ],
              ),
            ),
          ),
        ),
      );

      final f1TopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('field-1')),
      );
      final f2TopLeft = tester.getTopLeft(
        find.byKey(const ValueKey('field-2')),
      );
      final closeTopLeft = tester.getTopLeft(find.byIcon(Icons.close));

      expect(f1TopLeft.dy, equals(f2TopLeft.dy));
      expect(closeTopLeft.dx, greaterThan(f2TopLeft.dx));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ResponsiveFields with trailing fits at 320px and 200% text', (
    tester,
  ) async {
    await pumpNarrow(
      tester,
      ResponsiveFields(
        sizes: sizes,
        trailing: Padding(
          padding: EdgeInsets.symmetric(horizontal: sizes.thirdPadding),
          child: const Icon(Icons.close),
        ),
        children: const [
          TextField(key: ValueKey('narrow-field-1')),
          TextField(key: ValueKey('narrow-field-2')),
        ],
      ),
    );

    final f1TopLeft = tester.getTopLeft(
      find.byKey(const ValueKey('narrow-field-1')),
    );
    final f2TopLeft = tester.getTopLeft(
      find.byKey(const ValueKey('narrow-field-2')),
    );
    expect(f2TopLeft.dy, greaterThan(f1TopLeft.dy));
    expect(find.byIcon(Icons.close), findsOneWidget);
  });
}
