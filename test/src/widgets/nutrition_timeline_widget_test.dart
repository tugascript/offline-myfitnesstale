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

import 'dart:async';

import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/log_food_modal.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/nutrition_hour_row.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/nutrition_timeline_widget.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';

class _Foods extends FoodCubit {
  _Foods() : super(foodRepository: FoodRepository.create()) {
    emit(
      state.copyWith(
        foods: const [
          FoodDto(
            id: 1,
            name: 'Oats',
            category: FoodCategory.grainsAndCereals,
            servingSizeBaseGrams: 100,
            caloriesBase: 100,
            proteinBase: 10,
            carbsBase: 20,
            fatBase: 2,
            isFavorite: false,
            createdBy: CreatedBy.user,
            portions: [
              FoodPortionDto(
                id: 10,
                foodId: 1,
                portionName: 'Cup',
                gramWeight: 80,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Recipes extends RecipeCubit {
  _Recipes() : super(recipeRepository: RecipeRepository.create()) {
    emit(
      state.copyWith(
        recipes: const [
          RecipeDto(
            id: 2,
            name: 'Porridge',
            servingsYield: 1,
            servingCalories: 100,
            servingProtein: 10,
            servingCarbs: 20,
            servingFat: 2,
            createdBy: CreatedBy.user,
          ),
        ],
      ),
    );
  }
}

class _Macros extends MacroTrackingCubit {
  _Macros() : super(macroTrackingRepository: MacroTrackingRepository.create());

  QuickFoodLogInput? quickInput;
  bool quickSuccess = false;
  int quickSaves = 0;
  Completer<bool>? quickCompleter;

  @override
  Future<bool> logQuickFood(
    QuickFoodLogInput input, {
    DateTime? logTime,
    MealType mealType = MealType.snack,
  }) async {
    quickInput = input;
    loggedTime = logTime;
    quickSaves++;
    if (quickCompleter != null) {
      return quickCompleter!.future;
    }
    return quickSuccess;
  }

  DateTime? loggedTime;
  int? loggedFoodId;
  int? loggedPortionId;
  int? loggedAmount;
  int? loggedRecipeId;
  int? loggedServings;
  int foodCalls = 0;
  int recipeCalls = 0;
  bool foodSuccess = false;
  bool recipeSuccess = false;
  Completer<bool>? foodCompleter;

  @override
  Future<bool> logFoodItem({
    DateTime? logTime,
    required MealType mealType,
    required int foodId,
    int? portionId,
    required int amount,
  }) async {
    foodCalls++;
    loggedTime = logTime;
    loggedFoodId = foodId;
    loggedPortionId = portionId;
    loggedAmount = amount;
    if (foodCompleter != null) {
      return foodCompleter!.future;
    }
    return foodSuccess;
  }

  @override
  Future<bool> logRecipe({
    DateTime? logTime,
    required MealType mealType,
    required int recipeId,
    int servings = 1,
  }) async {
    recipeCalls++;
    loggedTime = logTime;
    loggedRecipeId = recipeId;
    loggedServings = servings;
    return recipeSuccess;
  }
}

MealLogDto _meal(int id, DateTime time) => MealLogDto(
  id: id,
  dailyLogId: 1,
  mealType: MealType.snack,
  logTime: time,
  totalCalories: 100,
  totalProtein: 10,
  totalCarbs: 20,
  totalFat: 2,
  items: [
    MealLogItemDto(
      id: id,
      mealLogId: id,
      foodId: 1,
      amount: 100,
      loggedFoodName: 'Food $id with a longer name',
      loggedCalories: 100,
      loggedProtein: 10,
      loggedCarbs: 20,
      loggedFat: 2,
    ),
  ],
);

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('timeline orders local hours and fits 320px at scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? addedHour;
      int? deletedItem;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: NutritionTimelineWidget(
                  meals: [
                    _meal(3, DateTime(2025, 1, 10, 8, 45).toUtc()),
                    _meal(1, DateTime(2025, 1, 10)),
                    _meal(2, DateTime(2025, 1, 10, 8, 5)),
                    _meal(4, DateTime(2025, 1, 10, 23, 59)),
                  ],
                  selectedDate: DateTime(2025, 1, 10),
                  onAdd: (hour) => addedHour = hour,
                  onDelete: (item) => deletedItem = item.id,
                ),
              ),
            ),
          ),
        ),
      );
      // Default compact view shows only logged hours (0, 8, 23) for past date.
      expect(find.byType(NutritionHourRow), findsNWidgets(3));
      expect(find.text('Breakfast'), findsNothing);
      expect(
        find.byKey(const ValueKey('nutrition-timeline-toggle-hours')),
        findsOneWidget,
      );
      expect(find.text('Show all 24h'), findsOneWidget);
      final eight = tester.widget<NutritionHourRow>(
        find.byKey(const ValueKey('nutrition-hour-8')),
      );
      expect(eight.meals.map((m) => m.id), [2, 3]);
      expect(find.text('200 kcal'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('nutrition-add-0')));
      expect(addedHour, 0);
      final delete = find.byTooltip('Delete Food 2 with a longer name');
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      expect(deletedItem, 2);
      final last = find.byKey(const ValueKey('nutrition-add-23'));
      await tester.ensureVisible(last);
      await tester.tap(last);
      expect(addedHour, 23);

      // Expand to all 24 hours and verify toggle back to compact mode.
      await tester.ensureVisible(
        find.byKey(const ValueKey('nutrition-timeline-toggle-hours')),
      );
      await tester.tap(
        find.byKey(const ValueKey('nutrition-timeline-toggle-hours')),
      );
      await tester.pump();
      expect(find.byType(NutritionHourRow), findsNWidgets(24));
      expect(find.text('Hide empty'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('nutrition-timeline-toggle-hours')),
      );
      await tester.pump();
      expect(find.byType(NutritionHourRow), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });
  }

  for (final recipe in [false, true]) {
    testWidgets(
      '${recipe ? 'recipe' : 'food'} logging keeps date and chosen time',
      (tester) async {
        final macros = _Macros();
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<FoodCubit>(create: (_) => _Foods()),
              BlocProvider<RecipeCubit>(create: (_) => _Recipes()),
              BlocProvider<MacroTrackingCubit>.value(value: macros),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: LogFoodModal(
                  selectedDate: DateTime(2025, 1, 10),
                  initialTime: const TimeOfDay(hour: 0, minute: 0),
                ),
              ),
            ),
          ),
        );
        addTearDown(macros.close);
        expect(find.byType(DropdownButtonFormField<MealType>), findsNothing);
        expect(find.text('00:00'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('log-food-time-btn')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TimePickerDialog>(find.byType(TimePickerDialog))
              .initialTime,
          const TimeOfDay(hour: 0, minute: 0),
        );
        await tester.tap(find.byTooltip('Switch to text input mode'));
        await tester.pumpAndSettle();
        final fields = find.descendant(
          of: find.byType(TimePickerDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), '9');
        await tester.enterText(fields.at(1), '15');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        if (recipe) {
          await tester.tap(find.text('Recipe'));
          await tester.pumpAndSettle();
        }
        final prefix = recipe ? 'log-recipe' : 'log-food';
        await tester.tap(find.byKey(ValueKey('$prefix-select-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(recipe ? 'Porridge (100 kcal/serv)' : 'Oats').last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('$prefix-confirm-btn')));
        await tester.pumpAndSettle();
        expect(macros.loggedTime, DateTime(2025, 1, 10, 9, 15));
        expect(
          recipe ? macros.loggedRecipeId : macros.loggedFoodId,
          recipe ? 2 : 1,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Quick Add logs totals at the chosen time at text scale $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final macros = _Macros();
        addTearDown(macros.close);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<FoodCubit>(create: (_) => _Foods()),
              BlocProvider<RecipeCubit>(create: (_) => _Recipes()),
              BlocProvider<MacroTrackingCubit>.value(value: macros),
            ],
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => LogFoodModal(
                        selectedDate: DateTime(2025, 1, 10),
                        initialTime: const TimeOfDay(hour: 23, minute: 0),
                      ),
                    ),
                    child: const Text('Open Log'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open Log'));
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        Future<void> enter(String field, String value) async {
          final finder = find.byKey(ValueKey('quick-add-$field-input'));
          await tester.ensureVisible(finder);
          await tester.enterText(finder, value);
          await tester.pumpAndSettle();
        }

        await tap(find.text('Quick Add'));
        final submit = find.byKey(const ValueKey('quick-add-confirm-btn'));
        await tap(submit);
        expect(macros.quickSaves, 0);
        await enter('name', '  Cafe lunch  ');
        await enter('protein', '-1');
        await tap(submit);
        expect(macros.quickSaves, 0);
        await enter('protein', '30');
        await enter('carbs', '60');
        await enter('fat', '15');
        final calories = find.byKey(const ValueKey('quick-add-calories-input'));
        expect(
          tester
              .widget<TextFormField>(
                find.descendant(
                  of: calories,
                  matching: find.byType(TextFormField),
                ),
              )
              .controller!
              .text,
          '495',
        );
        // The draft survives switching to the library and back.
        await tap(find.text('Food'));
        await tap(find.text('Quick Add'));
        await tap(submit);
        expect(macros.quickSaves, 1);
        expect(macros.quickInput?.name, 'Cafe lunch');
        expect(macros.quickInput?.calories, 495);
        expect(macros.quickInput?.protein, 30);
        expect(macros.quickInput?.carbs, 60);
        expect(macros.quickInput?.fat, 15);
        expect(macros.loggedTime, DateTime(2025, 1, 10, 23));
        expect(
          find.text('Could not save this entry. Please try again.'),
          findsOneWidget,
        );
        // Manual calories are submitted unchanged, and success closes the dialog.
        await tap(find.byKey(const ValueKey('quick-add-calculate-calories')));
        await enter('calories', '525');
        macros.quickSuccess = true;
        await tap(submit);
        expect(macros.quickSaves, 2);
        expect(macros.quickInput?.calories, 525);
        expect(find.byType(LogFoodModal), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'LogFoodModal uses AppModal, core buttons/dropdowns, inline validation, and portion selection',
    (tester) async {
      final macros = _Macros();
      addTearDown(macros.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>(create: (_) => _Foods()),
            BlocProvider<RecipeCubit>(create: (_) => _Recipes()),
            BlocProvider<MacroTrackingCubit>.value(value: macros),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: LogFoodModal(
                selectedDate: DateTime(2025, 1, 10),
                initialTime: const TimeOfDay(hour: 12, minute: 30),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AppModal), findsOneWidget);
      expect(find.text('Log Nutrition'), findsOneWidget);
      final dialog = tester.widget<Dialog>(find.byType(Dialog));
      final dialogTheme = Theme.of(tester.element(find.byType(Dialog)));
      expect(dialog.backgroundColor, dialogTheme.cardColor);
      final timeButton = tester.widget<AppTimePickerField>(
        find.byKey(const ValueKey('log-food-time-btn')),
      );
      expect(timeButton.filled, isFalse);
      expect(
        tester.widget(find.byKey(const ValueKey('log-food-select-dropdown'))),
        isA<AppDropdown<int>>(),
      );
      expect(
        tester.widget(find.byKey(const ValueKey('log-food-confirm-btn'))),
        isA<AppElevatedButton>(),
      );
      expect(
        tester.widget(
          find.byKey(
            const ValueKey('quick-add-confirm-btn'),
            skipOffstage: false,
          ),
        ),
        isA<AppElevatedButton>(),
      );

      // Missing food selection renders inline error without calling cubit.
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pump();
      expect(find.byKey(const ValueKey('log-food-error')), findsOneWidget);
      expect(find.text('Please select a food'), findsOneWidget);
      expect(macros.foodCalls, 0);

      // Selecting food clears error and reveals portion dropdown.
      await tester.tap(find.byKey(const ValueKey('log-food-select-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oats').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('log-food-error')), findsNothing);
      expect(
        find.byKey(const ValueKey('log-food-portion-dropdown')),
        findsOneWidget,
      );

      // Selecting portion switches label to Portion Count, toggles default 100 -> 1, and uses integer keyboard.
      final amountFieldBefore = tester.widget<AppTextFormField>(
        find.byKey(const ValueKey('log-food-amount-input')),
      );
      expect(amountFieldBefore.keyboardType, TextInputType.number);
      expect(amountFieldBefore.controller?.text, '100');

      await tester.tap(find.byKey(const ValueKey('log-food-portion-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cup (80g)').last);
      await tester.pumpAndSettle();
      expect(find.text('Portion Count'), findsOneWidget);
      expect(amountFieldBefore.controller?.text, '1');

      // Switching back to Grams restores untouched default 1 -> 100.
      await tester.tap(find.byKey(const ValueKey('log-food-portion-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grams').last);
      await tester.pumpAndSettle();
      expect(find.text('Amount (grams)'), findsOneWidget);
      expect(amountFieldBefore.controller?.text, '100');

      await tester.tap(find.byKey(const ValueKey('log-food-portion-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cup (80g)').last);
      await tester.pumpAndSettle();
      expect(amountFieldBefore.controller?.text, '1');

      await tester.enterText(
        find.byKey(const ValueKey('log-food-amount-input')),
        '0',
      );
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pump();
      expect(find.text('Enter a positive whole number'), findsOneWidget);
      expect(macros.foodCalls, 0);

      await tester.enterText(
        find.byKey(const ValueKey('log-food-amount-input')),
        '2',
      );
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();
      expect(macros.foodCalls, 1);
      expect(macros.loggedFoodId, 1);
      expect(macros.loggedPortionId, 10);
      expect(macros.loggedAmount, 2);
      expect(
        find.text('Could not log food. Please try again.'),
        findsOneWidget,
      );

      // Switching to Recipe tab clears previous error and validates recipe & servings.
      await tester.tap(find.text('Recipe'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('log-recipe-error')), findsNothing);
      expect(
        tester.widget(find.byKey(const ValueKey('log-recipe-select-dropdown'))),
        isA<AppDropdown<int>>(),
      );
      expect(
        tester
            .widget<AppTextFormField>(
              find.byKey(const ValueKey('log-recipe-servings-input')),
            )
            .keyboardType,
        TextInputType.number,
      );
      expect(
        tester.widget(find.byKey(const ValueKey('log-recipe-confirm-btn'))),
        isA<AppElevatedButton>(),
      );

      await tester.tap(find.byKey(const ValueKey('log-recipe-confirm-btn')));
      await tester.pump();
      expect(find.byKey(const ValueKey('log-recipe-error')), findsOneWidget);
      expect(find.text('Please select a recipe'), findsOneWidget);
      expect(macros.recipeCalls, 0);

      await tester.tap(
        find.byKey(const ValueKey('log-recipe-select-dropdown')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Porridge (100 kcal/serv)').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('log-recipe-servings-input')),
        '0',
      );
      await tester.tap(find.byKey(const ValueKey('log-recipe-confirm-btn')));
      await tester.pump();
      expect(find.text('Enter a positive whole number'), findsOneWidget);
      expect(macros.recipeCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LogFoodModal prevents double-submit while saving and closes dialog on success',
    (tester) async {
      final completer = Completer<bool>();
      final macros = _Macros()..foodCompleter = completer;
      addTearDown(() async {
        if (!completer.isCompleted) completer.complete(true);
        await macros.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>(create: (_) => _Foods()),
            BlocProvider<RecipeCubit>(create: (_) => _Recipes()),
            BlocProvider<MacroTrackingCubit>.value(value: macros),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => LogFoodModal(
                      selectedDate: DateTime(2025, 1, 10),
                      initialTime: const TimeOfDay(hour: 8, minute: 0),
                    ),
                  ),
                  child: const Text('Open Log'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Log'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('log-food-select-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oats').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pump();
      // Second tap while request is in flight must be ignored.
      await tester.tap(
        find.byKey(const ValueKey('log-food-confirm-btn')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(macros.foodCalls, 1);

      completer.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(LogFoodModal), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LogFoodModal locks pop, time button, and tabs during Quick Add submission and trims whitespace',
    (tester) async {
      final completer = Completer<bool>();
      final macros = _Macros()..quickCompleter = completer;
      addTearDown(() async {
        if (!completer.isCompleted) completer.complete(true);
        await macros.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>(create: (_) => _Foods()),
            BlocProvider<RecipeCubit>(create: (_) => _Recipes()),
            BlocProvider<MacroTrackingCubit>.value(value: macros),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => LogFoodModal(
                      selectedDate: DateTime(2025, 1, 10),
                      initialTime: const TimeOfDay(hour: 8, minute: 0),
                    ),
                  ),
                  child: const Text('Open Log'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Log'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Quick Add'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('quick-add-name-input')),
        '  Quick Shake  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-protein-input')),
        ' 25 ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-carbs-input')),
        ' 10 ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-fat-input')),
        ' 5 ',
      );
      await tester.pump();

      await tester.ensureVisible(
        find.byKey(const ValueKey('quick-add-confirm-btn')),
      );
      await tester.tap(find.byKey(const ValueKey('quick-add-confirm-btn')));
      await tester.pump();

      expect(macros.quickSaves, 1);
      expect(macros.quickInput?.name, 'Quick Shake');
      expect(macros.quickInput?.protein, 25);
      expect(macros.quickInput?.carbs, 10);
      expect(macros.quickInput?.fat, 5);
      expect(macros.quickInput?.calories, 185);

      final popScope = tester.widget<PopScope<dynamic>>(
        find.descendant(
          of: find.byType(LogFoodModal),
          matching: find.byWidgetPredicate((widget) => widget is PopScope),
        ),
      );
      expect(popScope.canPop, isFalse);
      await Navigator.of(tester.element(find.byType(LogFoodModal))).maybePop();
      await tester.pump();
      expect(find.byType(LogFoodModal), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(find.byType(LogFoodModal), findsOneWidget);

      final timeBtn = tester.widget<AppTimePickerField>(
        find.byKey(const ValueKey('log-food-time-btn')),
      );
      expect(timeBtn.isLoading, isTrue);

      // Tapping Food tab while Quick Add is saving must not switch away.
      await tester.tap(find.text('Food'), warnIfMissed: false);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('quick-add-name-input')),
        findsOneWidget,
      );

      completer.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(LogFoodModal), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
