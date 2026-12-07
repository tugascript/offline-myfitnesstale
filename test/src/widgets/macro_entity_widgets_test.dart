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
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_form_widget.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/ui/core/widgets/goal_phase_badge.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/active_macro_goal.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_card.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_type_badge.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/responsive_fields.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_details_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_details_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_form_widget.dart';

class _FakeMacroTrackingCubit extends MacroTrackingCubit {
  _FakeMacroTrackingCubit()
    : super(macroTrackingRepository: MacroTrackingRepository.create());

  final List<int> deletedGoalIds = [];

  @override
  Future<bool> deleteMacroGoal(int id) async {
    deletedGoalIds.add(id);
    return true;
  }
}

class _FakeFoodCubit extends FoodCubit {
  final List<FoodDto> catalogFoods;
  int getFoodsCallCount = 0;

  _FakeFoodCubit(
    List<FoodDto> foods, {
    List<FoodDto>? catalogFoods,
    String searchQuery = '',
  }) : catalogFoods = catalogFoods ?? foods,
       super(foodRepository: FoodRepository.create()) {
    emit(
      state.copyWith(
        foods: foods,
        foodPagination: state.foodPagination.copyWith(
          name: searchQuery,
          total: foods.length,
        ),
      ),
    );
  }

  @override
  Future<void> getFoods({
    String? search,
    FoodCategory? category,
    bool? isFavorite,
    int limit = 20,
    int offset = 0,
  }) async {
    getFoodsCallCount++;
  }

  @override
  Future<List<FoodDto>> getFoodsByIds(List<int> ids) async {
    final idSet = ids.toSet();
    return catalogFoods.where((f) => idSet.contains(f.id)).toList();
  }

  @override
  Future<List<FoodDto>> getUnfilteredFoods({int limit = 100}) async {
    return catalogFoods.take(limit).toList();
  }
}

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
    'food editor expands collapsed micronutrients and shows error when validation fails',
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

      final calciumField = find.byKey(
        const ValueKey('food-form-micro-calcium_mg'),
      );
      await tester.ensureVisible(calciumField);
      await tester.enterText(calciumField, '-5');

      // Collapse the micronutrients section before tapping Save.
      await tester.ensureVisible(microsSection);
      await tester.tap(microsSection);
      await tester.pumpAndSettle();
      expect(find.text('Must be 0 or more'), findsNothing);

      final button = find.byKey(const ValueKey('food-form-save-btn'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(submitted, isNull);
      expect(
        find.byKey(const ValueKey('food-form-micros-error')),
        findsOneWidget,
      );
      expect(find.text('Must be 0 or more'), findsOneWidget);

      await tester.ensureVisible(calciumField);
      await tester.enterText(calciumField, '150');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('food-form-micros-error')),
        findsNothing,
      );

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();

      expect(submitted?.micros.value?.calciumMg, 150);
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
    expect(find.text('Current Macro Goal'), findsOneWidget);
    expect(find.byType(GoalPhaseBadge), findsOneWidget);
    expect(find.byType(MacroGoalTypeBadge), findsOneWidget);
    expect(find.text('Maintain'), findsOneWidget);
    expect(find.text('Flat Week'), findsOneWidget);
    expect(find.text('2000 kcal / day'), findsOneWidget);
    expect(find.byTooltip('Edit Macro Goal'), findsOneWidget);
    expect(find.byTooltip('Delete Macro Goal'), findsOneWidget);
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
    expect(find.text('Current Macro Goal'), findsOneWidget);
    expect(find.byType(GoalPhaseBadge), findsOneWidget);
    expect(find.text('Cut'), findsOneWidget);
    expect(find.text('Calorie Cycling'), findsOneWidget);
    expect(find.text('Daily Average: 2000 kcal / day'), findsOneWidget);
    expect(find.text('Mon, Tue, Wed, Thu, Fri'), findsOneWidget);
    expect(find.text('Sat, Sun'), findsOneWidget);
  });

  testWidgets(
    'macro goal card renders phase, type badge, and deletes at 320px and 200% text',
    (tester) async {
      final cubit = _FakeMacroTrackingCubit();
      addTearDown(cubit.close);

      await pumpNarrow(
        tester,
        BlocProvider<MacroTrackingCubit>.value(
          value: cubit,
          child: Column(
            children: [
              MacroGoalCard(
                sizes: sizes,
                macroGoal: const MacroGoalDto(
                  id: 10,
                  name: 'Winter Bulk',
                  targetCalories: 2800,
                  targetProtein: 190,
                  targetCarbs: 340,
                  targetFat: 75,
                  targetWaterIntakeMl: 3000,
                  goalType: MacroGoalType.flat,
                  isActive: false,
                  phase: WeightGoalPhase.bulk,
                ),
              ),
              MacroGoalCard(
                sizes: sizes,
                macroGoal: const MacroGoalDto(
                  id: 11,
                  name: 'Summer Cut Cycling',
                  targetCalories: 1900,
                  targetProtein: 170,
                  targetCarbs: 160,
                  targetFat: 60,
                  goalType: MacroGoalType.calorieCycling,
                  isActive: false,
                  phase: WeightGoalPhase.cut,
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.byType(GoalPhaseBadge), findsNWidgets(2));
      expect(find.byType(MacroGoalTypeBadge), findsNWidgets(2));
      expect(find.text('Bulk'), findsOneWidget);
      expect(find.text('Cut'), findsOneWidget);
      expect(find.text('Flat Week'), findsOneWidget);
      expect(find.text('Calorie Cycling'), findsOneWidget);
      expect(find.text('2800 kcal'), findsOneWidget);
      expect(find.text('1900 kcal avg'), findsOneWidget);
      expect(find.text('Winter Bulk'), findsOneWidget);
      expect(find.text('Summer Cut Cycling'), findsOneWidget);

      final deleteBtn = find.byTooltip('Delete Macro Goal').first;
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(find.text('DELETE MACRO GOAL'), findsOneWidget);

      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
      expect(cubit.deletedGoalIds, [10]);
    },
  );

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

  testWidgets(
    'recipe editor validates empty ingredients inline, selects portion, and removes items with close icon',
    (tester) async {
      final foodCubit = _FakeFoodCubit(const [
        FoodDto(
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
              id: 10,
              foodId: 1,
              portionName: '1 cup',
              gramWeight: 80,
            ),
          ],
        ),
        FoodDto(
          id: 2,
          name: 'Banana',
          category: FoodCategory.fruits,
          servingSizeBaseGrams: 100,
          caloriesBase: 89,
          proteinBase: 1,
          carbsBase: 23,
          fatBase: 0,
          isFavorite: false,
          createdBy: CreatedBy.user,
        ),
      ]);
      addTearDown(foodCubit.close);

      RecipeInput? submitted;
      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecipeFormWidget(
                  sizes: sizes,
                  onSubmit: (input) => submitted = input,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Oatmeal Bowl',
      );
      final saveButton = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();

      expect(
        find.byKey(const ValueKey('recipe-form-ingredients-error')),
        findsOneWidget,
      );
      expect(submitted, isNull);

      final addButton = find.byKey(const ValueKey('recipe-form-add-item-btn'));
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('recipe-form-ingredients-error')),
        findsNothing,
      );
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.text('Amount (g)'), findsOneWidget);

      // Select portion "1 cup (80g)" for first ingredient.
      final portionDropdown = find.byKey(
        const ValueKey('recipe-form-item-portion-0'),
      );
      await tester.ensureVisible(portionDropdown);
      await tester.tap(portionDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 cup (80g)').last);
      await tester.pumpAndSettle();
      expect(find.text('Portion Count'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.descendant(
                of: find.byKey(const ValueKey('recipe-form-item-amount-0')),
                matching: find.byType(TextFormField),
              ),
            )
            .controller
            ?.text,
        '1',
      );

      // Switching back to Grams restores '100' when still at '1', then re-select portion.
      await tester.tap(
        find.byKey(const ValueKey('recipe-form-item-portion-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grams').last);
      await tester.pumpAndSettle();
      expect(find.text('Amount (g)'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.descendant(
                of: find.byKey(const ValueKey('recipe-form-item-amount-0')),
                matching: find.byType(TextFormField),
              ),
            )
            .controller
            ?.text,
        '100',
      );
      await tester.tap(
        find.byKey(const ValueKey('recipe-form-item-portion-0')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 cup (80g)').last);
      await tester.pumpAndSettle();

      // Add second ingredient, then remove it via close icon.
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close), findsNWidgets(2));

      final removeSecond = find.byKey(
        const ValueKey('recipe-form-remove-item-1'),
      );
      await tester.ensureVisible(removeSecond);
      await tester.tap(removeSecond);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-item-amount-0')),
        '2',
      );

      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();

      expect(submitted, isNotNull);
      expect(submitted!.name, 'Oatmeal Bowl');
      expect(submitted!.items, hasLength(1));
      expect(submitted!.items.first.foodId, 1);
      expect(submitted!.items.first.portionId, 10);
      expect(submitted!.items.first.amount, 2);
    },
  );

  testWidgets(
    'recipe ingredient lays out Food on row 1, Portion + Amount on row 2 with centered close button, and shows Grams when food has no portions',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final foodCubit = _FakeFoodCubit(const [
        FoodDto(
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
              id: 10,
              foodId: 1,
              portionName: '1 cup',
              gramWeight: 80,
            ),
          ],
        ),
        FoodDto(
          id: 2,
          name: 'Banana',
          category: FoodCategory.fruits,
          servingSizeBaseGrams: 100,
          caloriesBase: 89,
          proteinBase: 1,
          carbsBase: 23,
          fatBase: 0,
          isFavorite: false,
          createdBy: CreatedBy.user,
        ),
      ]);
      addTearDown(foodCubit.close);

      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: RecipeFormWidget(sizes: sizes, onSubmit: (_) {}),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('recipe-form-add-item-btn')));
      await tester.pumpAndSettle();

      final foodRect = tester.getRect(
        find.byKey(const ValueKey('recipe-form-item-food-0')),
      );
      final portionRect = tester.getRect(
        find.byKey(const ValueKey('recipe-form-item-portion-0')),
      );
      final amountRect = tester.getRect(
        find.byKey(const ValueKey('recipe-form-item-amount-0')),
      );
      final closeCenter = tester.getCenter(
        find.byKey(const ValueKey('recipe-form-remove-item-0')),
      );

      // Row 1 (Food) is above Row 2 (Portion + Amount side-by-side).
      expect(portionRect.top, greaterThan(foodRect.bottom));
      expect(amountRect.top, equals(portionRect.top));
      expect(amountRect.left, greaterThan(portionRect.right));
      // Delete button sits to the right and vertically centered across both rows.
      expect(closeCenter.dx, greaterThan(amountRect.right));
      expect(closeCenter.dy, greaterThan(foodRect.top));
      expect(closeCenter.dy, lessThan(amountRect.bottom));

      // Switch to Banana (no portions): Portion stays visible showing Grams (disabled).
      await tester.tap(find.byKey(const ValueKey('recipe-form-item-food-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Banana').last);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('recipe-form-item-portion-0')),
        findsOneWidget,
      );
      expect(find.text('Grams'), findsOneWidget);
      expect(find.text('Amount (g)'), findsOneWidget);
      final disabledPortion = tester.widget<DropdownButtonFormField<int?>>(
        find.descendant(
          of: find.byKey(const ValueKey('recipe-form-item-portion-0')),
          matching: find.byType(DropdownButtonFormField<int?>),
        ),
      );
      expect(disabledPortion.onChanged, isNull);
    },
  );

  testWidgets('recipe editor fits at 320px and 200% text', (tester) async {
    final foodCubit = _FakeFoodCubit(const [
      FoodDto(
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
            id: 10,
            foodId: 1,
            portionName: '1 cup',
            gramWeight: 80,
          ),
        ],
      ),
    ]);
    addTearDown(foodCubit.close);

    await pumpNarrow(
      tester,
      BlocProvider<FoodCubit>.value(
        value: foodCubit,
        child: RecipeFormWidget(
          sizes: sizes,
          initialRecipe: const RecipeDto(
            id: 1,
            name: 'Porridge',
            servingsYield: 2,
            servingCalories: 200,
            servingProtein: 5,
            servingCarbs: 30,
            servingFat: 4,
            createdBy: CreatedBy.user,
            items: [
              RecipeItemDto(
                id: 1,
                recipeId: 1,
                foodId: 1,
                portionId: 10,
                amount: 1,
                totalCalories: 200,
                totalProtein: 5,
                totalCarbs: 30,
                totalFat: 4,
              ),
            ],
          ),
          onSubmit: (_) {},
        ),
      ),
    );
    expect(find.byKey(const ValueKey('recipe-form-save-btn')), findsOneWidget);
  });

  testWidgets(
    'recipe editor loads referenced and unfiltered foods with hydrated portions when browse list is filtered',
    (tester) async {
      const oatsWithPortion = FoodDto(
        id: 1,
        name: 'Rolled Oats',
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
            id: 10,
            foodId: 1,
            portionName: '1 cup',
            gramWeight: 80,
          ),
        ],
      );
      const banana = FoodDto(
        id: 2,
        name: 'Banana',
        category: FoodCategory.fruits,
        servingSizeBaseGrams: 100,
        caloriesBase: 89,
        proteinBase: 1,
        carbsBase: 23,
        fatBase: 0,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );

      final foodCubit = _FakeFoodCubit(
        const [banana],
        catalogFoods: const [banana, oatsWithPortion],
        searchQuery: 'Banana',
      );
      addTearDown(foodCubit.close);

      RecipeInput? submitted;
      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecipeFormWidget(
                  sizes: sizes,
                  initialRecipe: const RecipeDto(
                    id: 5,
                    name: 'Oat Smoothie',
                    servingsYield: 1,
                    servingCalories: 200,
                    servingProtein: 5,
                    servingCarbs: 30,
                    servingFat: 4,
                    createdBy: CreatedBy.user,
                    items: [
                      RecipeItemDto(
                        id: 1,
                        recipeId: 5,
                        foodId: 1,
                        portionId: 10,
                        amount: 2,
                        totalCalories: 400,
                        totalProtein: 10,
                        totalCarbs: 60,
                        totalFat: 8,
                      ),
                    ],
                  ),
                  onSubmit: (input) => submitted = input,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rolled Oats'), findsOneWidget);
      expect(find.text('1 cup (80g)'), findsOneWidget);
      expect(find.text('Portion Count'), findsOneWidget);
      expect(foodCubit.getFoodsCallCount, 0);
      expect(foodCubit.state.foodPagination.name, 'Banana');

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(submitted, isNotNull);
      expect(submitted!.items, hasLength(1));
      expect(submitted!.items.first.foodId, 1);
      expect(submitted!.items.first.portionId, 10);
      expect(submitted!.items.first.amount, 2);
    },
  );

  testWidgets(
    'recipe editor clears orphaned portionId when portions are missing so submitted unit matches grams label',
    (tester) async {
      const oatsWithoutPortions = FoodDto(
        id: 1,
        name: 'Rolled Oats',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 50,
        caloriesBase: 200,
        proteinBase: 5,
        carbsBase: 30,
        fatBase: 4,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );

      final foodCubit = _FakeFoodCubit(const [oatsWithoutPortions]);
      addTearDown(foodCubit.close);

      RecipeInput? submitted;
      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecipeFormWidget(
                  sizes: sizes,
                  initialRecipe: const RecipeDto(
                    id: 6,
                    name: 'Legacy Oats',
                    servingsYield: 1,
                    servingCalories: 200,
                    servingProtein: 5,
                    servingCarbs: 30,
                    servingFat: 4,
                    createdBy: CreatedBy.user,
                    items: [
                      RecipeItemDto(
                        id: 1,
                        recipeId: 6,
                        foodId: 1,
                        portionId: 10,
                        amount: 100,
                        totalCalories: 400,
                        totalProtein: 10,
                        totalCarbs: 60,
                        totalFat: 8,
                      ),
                    ],
                  ),
                  onSubmit: (input) => submitted = input,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Amount (g)'), findsOneWidget);

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(submitted, isNotNull);
      expect(submitted!.items, hasLength(1));
      expect(submitted!.items.first.foodId, 1);
      expect(submitted!.items.first.portionId, isNull);
      expect(submitted!.items.first.amount, 100);
    },
  );

  testWidgets(
    'recipe editor uses fetched food when cached food has other portions but lacks referenced portion',
    (tester) async {
      const oatsWithOtherPortion = FoodDto(
        id: 1,
        name: 'Rolled Oats',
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
            id: 11,
            foodId: 1,
            portionName: '1 tbsp',
            gramWeight: 10,
          ),
        ],
      );
      const oatsWithAllPortions = FoodDto(
        id: 1,
        name: 'Rolled Oats',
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
            id: 10,
            foodId: 1,
            portionName: '1 cup',
            gramWeight: 80,
          ),
          FoodPortionDto(
            id: 11,
            foodId: 1,
            portionName: '1 tbsp',
            gramWeight: 10,
          ),
        ],
      );

      final foodCubit = _FakeFoodCubit(
        const [oatsWithOtherPortion],
        catalogFoods: const [oatsWithAllPortions],
      );
      addTearDown(foodCubit.close);

      RecipeInput? submitted;
      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RecipeFormWidget(
                  sizes: sizes,
                  initialRecipe: const RecipeDto(
                    id: 7,
                    name: 'Oatmeal',
                    servingsYield: 1,
                    servingCalories: 200,
                    servingProtein: 5,
                    servingCarbs: 30,
                    servingFat: 4,
                    createdBy: CreatedBy.user,
                    items: [
                      RecipeItemDto(
                        id: 1,
                        recipeId: 7,
                        foodId: 1,
                        portionId: 10,
                        amount: 2,
                        totalCalories: 400,
                        totalProtein: 10,
                        totalCarbs: 60,
                        totalFat: 8,
                      ),
                    ],
                  ),
                  onSubmit: (input) => submitted = input,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 cup (80g)'), findsOneWidget);
      expect(find.text('Portion Count'), findsOneWidget);

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      expect(submitted, isNotNull);
      expect(submitted!.items, hasLength(1));
      expect(submitted!.items.first.foodId, 1);
      expect(submitted!.items.first.portionId, 10);
      expect(submitted!.items.first.amount, 2);
    },
  );
}
