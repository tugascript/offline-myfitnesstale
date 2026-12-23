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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/paginated_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_portion_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/screens/log_nutrition_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/log_nutrition/log_food_quantity_sheet.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/log_nutrition/log_nutrition_search_list.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/log_nutrition/logged_session_items_sheet.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/nutrition_log_entry.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/edit_meal_log_item_sheet.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/water_intake_modal.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

class _TestMacroCubit extends MacroTrackingCubit {
  _TestMacroCubit()
    : super(macroTrackingRepository: MacroTrackingRepository.create());

  int? lastWaterMl;
  DateTime? lastWaterDate;
  bool waterSuccess = true;
  Completer<bool>? waterCompleter;
  bool logFoodSuccess = true;
  int logFoodCalls = 0;
  int _nextItemId = 100;
  final List<int> deletedItemIds = [];
  bool deleteItemSuccess = true;
  MealLogDto? _fakeLastLoggedMeal;

  @override
  MealLogDto? get lastLoggedMeal => _fakeLastLoggedMeal;

  @override
  Future<bool> adjustWaterIntake(int deltaMl, {DateTime? date}) async {
    final current = 500;
    final remaining = 100000 - current;
    final safeDelta = deltaMl > remaining ? remaining : deltaMl;
    lastWaterMl = (current + safeDelta).clamp(0, 100000);
    lastWaterDate = date;
    if (waterCompleter != null) return waterCompleter!.future;
    return waterSuccess;
  }

  @override
  Future<bool> updateWaterIntake(int waterIntakeMl, {DateTime? date}) async {
    lastWaterMl = waterIntakeMl;
    lastWaterDate = date;
    if (waterCompleter != null) return waterCompleter!.future;
    return waterSuccess;
  }

  @override
  Future<bool> logFoodItem({
    DateTime? logTime,
    required MealType mealType,
    required int foodId,
    int? portionId,
    required int amount,
    void Function(MealLogDto savedMeal)? onSaved,
  }) async {
    logFoodCalls++;
    if (logFoodSuccess) {
      final id = _nextItemId++;
      final existingMeals = state.selectedDailyLog?.meals ?? const [];
      final newItem = MealLogItemDto(
        id: id,
        mealLogId: id,
        foodId: foodId,
        portionId: portionId,
        amount: amount,
        loggedFoodName: 'Chicken Breast',
        loggedCalories: (165 * amount / 100).round(),
        loggedProtein: (31 * amount / 100).round(),
        loggedCarbs: 0,
        loggedFat: (4 * amount / 100).round(),
      );
      final newMeal = MealLogDto(
        id: id,
        dailyLogId: 1,
        mealType: mealType,
        logTime: (logTime ?? DateTime(2026, 6, 15, 12, 0)),
        totalCalories: newItem.loggedCalories,
        totalProtein: newItem.loggedProtein,
        totalCarbs: newItem.loggedCarbs,
        totalFat: newItem.loggedFat,
        items: [newItem],
      );
      _fakeLastLoggedMeal = newMeal;
      onSaved?.call(newMeal);
      final nextMeals = [...existingMeals, newMeal];
      emit(
        state.copyWith(
          selectedDailyLog: Nullable(
            DailyNutritionLogDto(
              id: 1,
              date: 20260615,
              waterIntakeMl: 0,
              totalCalories: nextMeals.fold(0, (s, m) => s + m.totalCalories),
              totalProtein: nextMeals.fold(0, (s, m) => s + m.totalProtein),
              totalCarbs: nextMeals.fold(0, (s, m) => s + m.totalCarbs),
              totalFat: nextMeals.fold(0, (s, m) => s + m.totalFat),
              totalFiber: 0,
              meals: nextMeals,
            ),
          ),
        ),
      );
    }
    return logFoodSuccess;
  }

  int? updatedFoodItemId;
  int? updatedFoodAmount;
  int? updatedFoodPortionId;
  DateTime? updatedFoodTime;
  int? updatedRecipeItemId;
  int? updatedRecipeServings;
  DateTime? updatedRecipeTime;
  int? updatedQuickItemId;
  QuickFoodLogInput? updatedQuickInput;
  DateTime? updatedQuickTime;

  @override
  Future<bool> updateLoggedFoodItem({
    required int itemId,
    required int amount,
    int? portionId,
    DateTime? logTime,
  }) async {
    updatedFoodItemId = itemId;
    updatedFoodAmount = amount;
    updatedFoodPortionId = portionId;
    updatedFoodTime = logTime;
    return true;
  }

  @override
  Future<bool> updateLoggedRecipeItem({
    required int itemId,
    required int servings,
    DateTime? logTime,
  }) async {
    updatedRecipeItemId = itemId;
    updatedRecipeServings = servings;
    updatedRecipeTime = logTime;
    return true;
  }

  @override
  Future<bool> updateQuickFoodItem({
    required int itemId,
    required QuickFoodLogInput input,
    DateTime? logTime,
  }) async {
    updatedQuickItemId = itemId;
    updatedQuickInput = input;
    updatedQuickTime = logTime;
    return true;
  }

  @override
  Future<bool> deleteMealLogItem(int itemId) async {
    deletedItemIds.add(itemId);
    if (!deleteItemSuccess) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to delete item',
            ),
          ),
        ),
      );
      return false;
    }
    final current = state.selectedDailyLog;
    if (current != null) {
      final nextMeals = current.meals
          .map(
            (m) => m.copyWith(
              items: m.items.where((i) => i.id != itemId).toList(),
            ),
          )
          .where((m) => m.items.isNotEmpty)
          .toList();
      emit(
        state.copyWith(
          selectedDailyLog: Nullable(current.copyWith(meals: nextMeals)),
        ),
      );
    }
    return true;
  }
}

class _TestFoodCubit extends FoodCubit {
  final List<FoodDto> allFoods;
  final List<String?> searchQueries = [];

  _TestFoodCubit(this.allFoods)
    : super(foodRepository: FoodRepository.create());

  @override
  Future<({FoodDto? item, bool notFound})> getFoodById(int id) async {
    final found = allFoods.where((food) => food.id == id).firstOrNull;
    return (item: found, notFound: found == null);
  }

  @override
  Future<List<FoodDto>> getFoodsByIds(List<int> ids) async =>
      allFoods.where((food) => ids.contains(food.id)).toList();

  @override
  Future<({PaginatedDto<FoodDto, Food>? page, ErrorState? error})>
  searchFoodsPage({
    String? search,
    FoodCategory? category,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final trimmed = search?.trim().toLowerCase() ?? '';
    searchQueries.add(search);
    final filtered = allFoods.where((food) {
      if (trimmed.isNotEmpty && !food.name.toLowerCase().contains(trimmed)) {
        return false;
      }
      if (category != null && food.category != category) return false;
      if (isFavorite && !food.isFavorite) return false;
      return true;
    }).toList();
    return (
      page: PaginatedDto<FoodDto, Food>(
        data: offset == 0 ? filtered : const [],
        total: filtered.length,
        limit: limit,
        offset: offset,
      ),
      error: null,
    );
  }
}

class _TestRecipeCubit extends RecipeCubit {
  final List<RecipeDto> allRecipes;

  _TestRecipeCubit(this.allRecipes)
    : super(recipeRepository: RecipeRepository.create());

  @override
  Future<({RecipeDto? item, bool notFound})> getRecipeSummary(int id) async {
    final found = allRecipes.where((recipe) => recipe.id == id).firstOrNull;
    return (item: found, notFound: found == null);
  }

  @override
  Future<({PaginatedDto<RecipeDto, Recipe>? page, ErrorState? error})>
  searchRecipesPage({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final trimmed = search?.trim().toLowerCase() ?? '';
    final filtered = allRecipes.where((recipe) {
      if (trimmed.isNotEmpty && !recipe.name.toLowerCase().contains(trimmed)) {
        return false;
      }
      if (isFavorite && !recipe.isFavorite) return false;
      return true;
    }).toList();
    return (
      page: PaginatedDto<RecipeDto, Recipe>(
        data: offset == 0 ? filtered : const [],
        total: filtered.length,
        limit: limit,
        offset: offset,
      ),
      error: null,
    );
  }
}

const _sampleFood = FoodDto(
  id: 1,
  name: 'Chicken Breast',
  category: FoodCategory.meatAndPoultry,
  servingSizeBaseGrams: 100,
  caloriesBase: 165,
  proteinBase: 31,
  carbsBase: 0,
  fatBase: 4,
  isFavorite: true,
  createdBy: CreatedBy.user,
);

const _sampleRecipe = RecipeDto(
  id: 10,
  name: 'Protein Bowl',
  servingsYield: 2,
  servingCalories: 400,
  servingProtein: 40,
  servingCarbs: 35,
  servingFat: 10,
  isFavorite: true,
  createdBy: CreatedBy.user,
);

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(DailyNutritionLog.table);
      await txn.delete(Recipe.table);
      await txn.delete(Food.table);
    });
  });

  test('FoodCubit.searchFoodsPage does not mutate FoodState', () async {
    final repo = FoodRepository.create();
    final created = await repo.createFood(
      const FoodInput(
        name: 'Chicken Breast',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 165,
        proteinBase: 31,
        carbsBase: 0,
        fatBase: 4,
        isFavorite: true,
        portions: [],
      ),
    );
    expect(created.isOk(), isTrue);

    final cubit = FoodCubit(foodRepository: repo);
    addTearDown(cubit.close);

    final initialState = cubit.state;
    final states = <Object>[];
    final sub = cubit.stream.listen(states.add);
    addTearDown(sub.cancel);

    final response = await cubit.searchFoodsPage(
      search: '  chicken  ',
      category: FoodCategory.meatAndPoultry,
      isFavorite: true,
    );

    expect(response.error, isNull);
    expect(response.page?.data.map((f) => f.name), ['Chicken Breast']);
    expect(cubit.state, initialState);
    expect(states, isEmpty);

    final miss = await cubit.searchFoodsPage(search: 'nonexistent-xyz');
    expect(miss.error, isNull);
    expect(miss.page?.data, isEmpty);
    expect(cubit.state, initialState);
    expect(states, isEmpty);
  });

  test('RecipeCubit.searchRecipesPage does not mutate RecipeState', () async {
    final foodRepo = FoodRepository.create();
    final createdFood = await foodRepo.createFood(
      const FoodInput(
        name: 'Rice',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 130,
        proteinBase: 3,
        carbsBase: 28,
        fatBase: 0,
        portions: [],
      ),
    );
    expect(createdFood.isOk(), isTrue);

    final repo = RecipeRepository.create();
    final created = await repo.createRecipe(
      RecipeInput(
        name: 'Protein Bowl',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: createdFood.value.id, amount: 100)],
      ),
    );
    expect(created.isOk(), isTrue);
    final favResult = await repo.toggleFavorite(created.value.id);
    expect(favResult.isOk(), isTrue);

    final cubit = RecipeCubit(recipeRepository: repo);
    addTearDown(cubit.close);

    final initialState = cubit.state;
    final states = <Object>[];
    final sub = cubit.stream.listen(states.add);
    addTearDown(sub.cancel);

    final response = await cubit.searchRecipesPage(
      search: '  bowl  ',
      isFavorite: true,
    );

    expect(response.error, isNull);
    expect(response.page?.data.map((r) => r.name), ['Protein Bowl']);
    expect(cubit.state, initialState);
    expect(states, isEmpty);

    final miss = await cubit.searchRecipesPage(search: 'nonexistent-xyz');
    expect(miss.error, isNull);
    expect(miss.page?.data, isEmpty);
    expect(cubit.state, initialState);
    expect(states, isEmpty);
  });

  testWidgets(
    'WaterIntakeModal supports Add presets, live preview, clamping, Set Total, error callout, and save lock',
    (tester) async {
      final date = DateTime(2026, 6, 15);
      final macros = _TestMacroCubit();
      addTearDown(macros.close);

      await tester.pumpWidget(
        BlocProvider<MacroTrackingCubit>.value(
          value: macros,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => WaterIntakeModal.show(
                    context,
                    currentWaterMl: 500,
                    targetWaterMl: 2500,
                    selectedDate: date,
                  ),
                  child: const Text('Open Water'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Water'));
      await tester.pumpAndSettle();

      expect(find.text('500 → 750 / 2500 ml'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('water-intake-preset-500')));
      await tester.pump();
      expect(find.text('500 → 1000 / 2500 ml'), findsOneWidget);

      // Clamping check when adding a huge number.
      await tester.enterText(
        find.byKey(const ValueKey('water-intake-amount-input')),
        '200000',
      );
      await tester.pump();
      expect(find.text('500 → 100000 / 2500 ml'), findsOneWidget);

      // Failure shows inline callout and keeps modal open.
      macros.waterSuccess = false;
      await tester.tap(find.byKey(const ValueKey('water-intake-save-btn')));
      await tester.pumpAndSettle();
      expect(macros.lastWaterMl, 100000);
      expect(macros.lastWaterDate, date);
      expect(find.byKey(const ValueKey('water-intake-error')), findsOneWidget);
      expect(find.byType(WaterIntakeModal), findsOneWidget);

      // Switch to Set Total and verify save lock while completing.
      await tester.tap(find.text('Set Total'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('water-intake-total-input')),
        '1750',
      );
      await tester.pump();
      expect(find.text('500 → 1750 / 2500 ml'), findsOneWidget);

      final completer = Completer<bool>();
      macros.waterCompleter = completer;
      await tester.tap(find.byKey(const ValueKey('water-intake-save-btn')));
      await tester.pump();
      expect(macros.lastWaterMl, 1750);

      final popScope = tester.widget<PopScope<dynamic>>(
        find.descendant(
          of: find.byType(WaterIntakeModal),
          matching: find.byWidgetPredicate((w) => w is PopScope),
        ),
      );
      expect(popScope.canPop, isFalse);

      completer.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(WaterIntakeModal), findsNothing);
    },
  );

  testWidgets(
    'LogNutritionScreen supports debounced search, empty state Create Food shortcut, and multi-item logging with Done snackbar action',
    (tester) async {
      final macros = _TestMacroCubit();
      final foods = _TestFoodCubit(const [_sampleFood]);
      final recipes = _TestRecipeCubit(const [_sampleRecipe]);
      addTearDown(macros.close);
      addTearDown(foods.close);
      addTearDown(recipes.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LogNutritionScreen(
                        selectedDate: DateTime(2026, 6, 15),
                      ),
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

      // Log an item -> stays on LogNutritionScreen, shows session count badge and Done snackbar action.
      await tester.tap(find.byKey(const ValueKey('log-food-item-1')));
      await tester.pumpAndSettle();
      expect(find.byType(LogFoodQuantitySheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();

      expect(macros.logFoodCalls, 1);
      expect(find.byType(LogNutritionScreen), findsOneWidget);
      expect(find.text('1 logged'), findsOneWidget);
      expect(find.text('Logged Chicken Breast'), findsOneWidget);

      // Search for a non-matching query -> debounces 250ms -> shows Create Food shortcut.
      await tester.enterText(
        find.byKey(const ValueKey('log-food-search-input')),
        'NoSuchFood',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('No matching foods found'), findsOneWidget);
      expect(find.byKey(const ValueKey('log-food-create-btn')), findsOneWidget);

      // Verify close icon and non-persistent timeout alongside the Finish action.
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.showCloseIcon, isTrue);
      expect(snackBar.persist, isFalse);

      // Finish action on snackbar closes LogNutritionScreen AND hides the snackbar.
      await tester.tap(find.widgetWithText(SnackBarAction, 'Finish'));
      await tester.pumpAndSettle();
      expect(find.byType(LogNutritionScreen), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets(
    'Post-log snackbar auto-dismisses after duration even with Finish action and close icon',
    (tester) async {
      final macros = _TestMacroCubit();
      final foods = _TestFoodCubit(const [_sampleFood]);
      final recipes = _TestRecipeCubit(const [_sampleRecipe]);
      addTearDown(macros.close);
      addTearDown(foods.close);
      addTearDown(recipes.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: LogNutritionScreen(selectedDate: DateTime(2026, 6, 15)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('log-food-item-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();

      expect(find.text('Logged Chicken Breast'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.persist, isFalse);
      expect(snackBar.showCloseIcon, isTrue);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Logged Chicken Breast'), findsNothing);
      expect(find.byType(LogNutritionScreen), findsOneWidget);
    },
  );

  testWidgets(
    'LoggedSessionItemsSheet opens from session count badge, sums macros, and deletes items',
    (tester) async {
      final macros = _TestMacroCubit();
      final foods = _TestFoodCubit(const [_sampleFood]);
      final recipes = _TestRecipeCubit(const [_sampleRecipe]);
      addTearDown(macros.close);
      addTearDown(foods.close);
      addTearDown(recipes.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: LogNutritionScreen(
              selectedDate: DateTime(2026, 6, 15),
              initialTime: const TimeOfDay(hour: 12, minute: 30),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Log two items (100g then 200g)
      await tester.tap(find.byKey(const ValueKey('log-food-item-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();
      expect(find.text('1 logged'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('log-food-item-1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('log-food-amount-input')),
        '200',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();
      expect(find.text('2 logged'), findsOneWidget);

      // Open session items sheet
      await tester.tap(
        find.byKey(const ValueKey('log-nutrition-session-count')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoggedSessionItemsSheet), findsOneWidget);
      expect(find.text('495 kcal'), findsOneWidget);
      expect(find.text('(2 items)'), findsOneWidget);
      expect(find.text('100g'), findsOneWidget);
      expect(find.text('200g'), findsOneWidget);

      // Delete first item (id 100) -> updates summary live
      await tester.tap(find.byKey(const ValueKey('session-logged-delete-100')));
      await tester.pumpAndSettle();
      expect(macros.deletedItemIds, [100]);
      expect(find.text('330 kcal'), findsOneWidget);
      expect(find.text('(1 item)'), findsOneWidget);

      // Delete last item (id 101) -> closes sheet and hides badge
      await tester.tap(find.byKey(const ValueKey('session-logged-delete-101')));
      await tester.pumpAndSettle();
      expect(macros.deletedItemIds, [100, 101]);
      expect(find.byType(LoggedSessionItemsSheet), findsNothing);
      expect(
        find.byKey(const ValueKey('log-nutrition-session-count')),
        findsNothing,
      );
    },
  );

  test('MacroTrackingRepository updates logged food, recipe, and quick add entries transactionally', () async {
    final foodRepo = FoodRepository.create();
    final recipeRepo = RecipeRepository.create();
    final macroRepo = MacroTrackingRepository.create();

    final foodResult = await foodRepo.createFood(
      const FoodInput(
        name: 'Oats',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 380,
        proteinBase: 13,
        carbsBase: 67,
        fatBase: 7,
        portions: [FoodPortionInput(portionName: 'Cup', gramWeight: 80)],
      ),
    );
    expect(foodResult.isOk(), isTrue);
    final food = foodResult.value;
    final cupPortionId = food.portions.single.id;

    final recipeResult = await recipeRepo.createRecipe(
      RecipeInput(
        name: 'Oats Bowl',
        servingsYield: 2,
        items: [RecipeItemInput(foodId: food.id, amount: 200)],
      ),
    );
    expect(recipeResult.isOk(), isTrue);
    final recipe = recipeResult.value;

    // Food log update (grams -> portion + new hour)
    final initialTime = DateTime(2026, 6, 15, 8, 0);
    final movedTime = DateTime(2026, 6, 15, 11, 30);
    final loggedFood = await macroRepo.logFoodItem(
      mealType: MealType.breakfast,
      foodId: food.id,
      amount: 100,
      logTime: initialTime,
    );
    expect(loggedFood.isOk(), isTrue);
    final foodItemId = loggedFood.value.items.single.id;

    final badFoodUpdate = await macroRepo.updateLoggedFoodItem(
      itemId: foodItemId,
      amount: 0,
    );
    expect(badFoodUpdate.isErr(), isTrue);

    final updatedFood = await macroRepo.updateLoggedFoodItem(
      itemId: foodItemId,
      amount: 2,
      portionId: cupPortionId,
      logTime: movedTime,
    );
    expect(updatedFood.isOk(), isTrue);
    // 2 cups * 80g = 160g => scale 1.6
    expect(updatedFood.value.totalCalories, (380 * 1.6).round());
    expect(updatedFood.value.items.single.portionName, 'Cup');
    expect(updatedFood.value.logTime.toLocal().hour, 11);
    expect(updatedFood.value.logTime.toLocal().minute, 30);

    // Recipe log update (1 serving -> 3 servings)
    final loggedRecipe = await macroRepo.logRecipe(
      mealType: MealType.lunch,
      recipeId: recipe.id,
      servings: 1,
      logTime: initialTime,
    );
    expect(loggedRecipe.isOk(), isTrue);
    final recipeItemId = loggedRecipe.value.items.single.id;

    final updatedRecipe = await macroRepo.updateLoggedRecipeItem(
      itemId: recipeItemId,
      servings: 3,
      logTime: movedTime,
    );
    expect(updatedRecipe.isOk(), isTrue);
    expect(updatedRecipe.value.totalCalories, recipe.servingCalories * 3);
    expect(
      updatedRecipe.value.items.single.loggedFoodName,
      'Oats Bowl (3 servings)',
    );

    // Quick add update
    final loggedQuick = await macroRepo.logQuickFood(
      const QuickFoodLogInput(
        name: 'Snack',
        calories: 200,
        protein: 10,
        carbs: 20,
        fat: 5,
      ),
      logTime: initialTime,
    );
    expect(loggedQuick.isOk(), isTrue);
    final quickItemId = loggedQuick.value.items.single.id;

    final updatedQuick = await macroRepo.updateQuickFoodItem(
      itemId: quickItemId,
      input: const QuickFoodLogInput(
        name: 'Big Snack',
        calories: 350,
        protein: 20,
        carbs: 35,
        fat: 10,
      ),
      logTime: movedTime,
    );
    expect(updatedQuick.isOk(), isTrue);
    expect(updatedQuick.value.totalCalories, 350);
    expect(updatedQuick.value.items.single.loggedFoodName, 'Big Snack');

    // Missing item returns notFound
    final missing = await macroRepo.updateQuickFoodItem(
      itemId: 999999,
      input: const QuickFoodLogInput(
        name: 'Ghost',
        calories: 100,
        protein: 5,
        carbs: 10,
        fat: 2,
      ),
    );
    expect(missing.isErr(), isTrue);

    // Cross-day logTime is rejected
    final crossDay = await macroRepo.updateQuickFoodItem(
      itemId: quickItemId,
      input: const QuickFoodLogInput(
        name: 'Big Snack',
        calories: 350,
        protein: 20,
        carbs: 35,
        fat: 10,
      ),
      logTime: DateTime(2026, 6, 16, 11, 30),
    );
    expect(crossDay.isErr(), isTrue);
  });

  testWidgets(
    'EditMealLogItemSheet edits Food, Recipe, and Quick Add entries with live preview and preserves custom calories',
    (tester) async {
      final macros = _TestMacroCubit();
      final foods = _TestFoodCubit(const [_sampleFood]);
      final recipes = _TestRecipeCubit(const [_sampleRecipe]);
      addTearDown(macros.close);
      addTearDown(foods.close);
      addTearDown(recipes.close);

      final logTime = DateTime(2026, 6, 15, 12, 0);
      final foodMeal = MealLogDto(
        id: 1,
        dailyLogId: 1,
        mealType: MealType.lunch,
        logTime: logTime,
        totalCalories: 165,
        totalProtein: 31,
        totalCarbs: 0,
        totalFat: 4,
        items: const [
          MealLogItemDto(
            id: 11,
            mealLogId: 1,
            foodId: 1,
            amount: 100,
            loggedFoodName: 'Chicken Breast',
            loggedCalories: 165,
            loggedProtein: 31,
            loggedCarbs: 0,
            loggedFat: 4,
          ),
        ],
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => NutritionLogEntry(
                  item: foodMeal.items.single,
                  logTime: foodMeal.logTime,
                  onEdit: () => EditMealLogItemSheet.show(
                    context,
                    meal: foodMeal,
                    item: foodMeal.items.single,
                  ),
                  onDelete: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('edit-log-item-11')));
      await tester.pumpAndSettle();
      expect(find.byType(EditMealLogItemSheet), findsOneWidget);
      expect(find.text('165 kcal'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('edit-log-amount-input')),
        '200',
      );
      await tester.pump();
      expect(find.text('330 kcal'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-log-save-btn')));
      await tester.pumpAndSettle();
      expect(macros.updatedFoodItemId, 11);
      expect(macros.updatedFoodAmount, 200);
      expect(find.byType(EditMealLogItemSheet), findsNothing);

      // Recipe edit
      final recipeMeal = MealLogDto(
        id: 2,
        dailyLogId: 1,
        mealType: MealType.dinner,
        recipeId: 10,
        logTime: logTime,
        totalCalories: 400,
        totalProtein: 40,
        totalCarbs: 35,
        totalFat: 10,
        items: const [
          MealLogItemDto(
            id: 22,
            mealLogId: 2,
            amount: 1,
            loggedFoodName: 'Protein Bowl (1 serving)',
            loggedCalories: 400,
            loggedProtein: 40,
            loggedCarbs: 35,
            loggedFat: 10,
          ),
        ],
      );
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => EditMealLogItemSheet.show(
                    context,
                    meal: recipeMeal,
                    item: recipeMeal.items.single,
                  ),
                  child: const Text('Open Recipe Edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Recipe Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-log-servings-input')),
        '2',
      );
      await tester.pump();
      expect(find.text('800 kcal'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-log-save-btn')));
      await tester.pumpAndSettle();
      expect(macros.updatedRecipeItemId, 22);
      expect(macros.updatedRecipeServings, 2);

      // Quick Add with custom calories (10P/10C/10F = 170 computed, logged = 250)
      final quickMeal = MealLogDto(
        id: 3,
        dailyLogId: 1,
        mealType: MealType.snack,
        logTime: logTime,
        totalCalories: 250,
        totalProtein: 10,
        totalCarbs: 10,
        totalFat: 10,
        items: const [
          MealLogItemDto(
            id: 33,
            mealLogId: 3,
            amount: 1,
            loggedFoodName: 'Cafe Pastry',
            loggedCalories: 250,
            loggedProtein: 10,
            loggedCarbs: 10,
            loggedFat: 10,
          ),
        ],
      );
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macros),
            BlocProvider<FoodCubit>.value(value: foods),
            BlocProvider<RecipeCubit>.value(value: recipes),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => EditMealLogItemSheet.show(
                    context,
                    meal: quickMeal,
                    item: quickMeal.items.single,
                  ),
                  child: const Text('Open Quick Edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Quick Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-log-save-btn')));
      await tester.pumpAndSettle();
      expect(macros.updatedQuickItemId, 33);
      expect(macros.updatedQuickInput?.calories, 250);
    },
  );

  test('MacroTrackingCubit patches daily log in memory and preserves meals reference on water update', () async {
    final foodRepo = FoodRepository.create();
    final foodResult = await foodRepo.createFood(
      const FoodInput(
        name: 'Banana',
        category: FoodCategory.fruits,
        servingSizeBaseGrams: 100,
        caloriesBase: 90,
        proteinBase: 1,
        carbsBase: 23,
        fatBase: 0,
        portions: [],
      ),
    );
    expect(foodResult.isOk(), isTrue);
    final food = foodResult.value;

    final cubit = MacroTrackingCubit(
      macroTrackingRepository: MacroTrackingRepository.create(),
    );
    addTearDown(cubit.close);

    final date = DateTime(2026, 6, 15, 9, 0);
    await cubit.getDailyLog(date);
    expect(cubit.state.selectedDailyLog, isNotNull);
    expect(cubit.state.selectedDailyLog!.meals, isEmpty);

    // Log food patches selectedDailyLog in-memory and populates lastLoggedMeal.
    final logged = await cubit.logFoodItem(
      mealType: MealType.breakfast,
      foodId: food.id,
      amount: 100,
      logTime: date,
    );
    expect(logged, isTrue);
    expect(cubit.lastLoggedMeal, isNotNull);
    expect(cubit.state.isLoading, isFalse);
    expect(cubit.state.selectedDailyLog!.totalCalories, 90);
    final mealsBeforeWater = cubit.state.selectedDailyLog!.meals;
    final itemId = cubit.lastLoggedMeal!.items.single.id;

    // Water update preserves the exact meals list reference.
    final watered = await cubit.updateWaterIntake(500, date: date);
    expect(watered, isTrue);
    expect(cubit.state.selectedDailyLog!.waterIntakeMl, 500);
    expect(
      identical(cubit.state.selectedDailyLog!.meals, mealsBeforeWater),
      isTrue,
    );

    // Edit patches totals in-memory.
    final edited = await cubit.updateLoggedFoodItem(
      itemId: itemId,
      amount: 200,
      logTime: date,
    );
    expect(edited, isTrue);
    expect(cubit.state.selectedDailyLog!.totalCalories, 180);

    // Delete removes item and updates totals in-memory.
    final deleted = await cubit.deleteMealLogItem(itemId);
    expect(deleted, isTrue);
    expect(cubit.state.selectedDailyLog!.meals, isEmpty);
    expect(cubit.state.selectedDailyLog!.totalCalories, 0);

    // Rapid concurrent water increments must both persist (500 + 250 + 250 = 1000).
    await cubit.updateWaterIntake(500, date: date);
    final inc1 = cubit.adjustWaterIntake(250, date: date);
    final inc2 = cubit.adjustWaterIntake(250, date: date);
    await Future.wait([inc1, inc2]);
    expect(cubit.state.selectedDailyLog!.waterIntakeMl, 1000);

    // Int64-max delta must clamp instead of overflowing to 0.
    await cubit.adjustWaterIntake(9223372036854775807, date: date);
    expect(cubit.state.selectedDailyLog!.waterIntakeMl, 100000);

    // Concurrent water update + meal delete must not resurrect the deleted item.
    final reLogged = await cubit.logFoodItem(
      mealType: MealType.lunch,
      foodId: food.id,
      amount: 100,
      logTime: date,
    );
    expect(reLogged, isTrue);
    final secondItemId = cubit.lastLoggedMeal!.items.single.id;

    final waterFuture = cubit.updateWaterIntake(750, date: date);
    final deleteFuture = cubit.deleteMealLogItem(secondItemId);
    await Future.wait([waterFuture, deleteFuture]);
    expect(cubit.state.selectedDailyLog!.waterIntakeMl, 750);
    expect(cubit.state.selectedDailyLog!.meals, isEmpty);
  });

  testWidgets(
    'LogNutritionSearchList ignores duplicate loadMore while loading without stalling initial request',
    (tester) async {
      final initialCompleter = Completer<LogSearchFetchResult<FoodDto>>();
      var calls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LogNutritionSearchList<FoodDto>(
              searchHint: 'Search foods...',
              searchInputKey: const ValueKey('test-search'),
              entityName: 'foods',
              errorTitle: 'Error',
              emptyMessage: 'Empty',
              filteredEmptyMessage: 'No matches',
              createButtonLabel: 'Create',
              createButtonKey: const ValueKey('test-create'),
              hasActiveFilters: false,
              filterReloadVersion: 0,
              fetchPage: (search, limit, offset) {
                calls++;
                return initialCompleter.future;
              },
              itemBuilder: (_, item) => Text(item.name),
              headerBuilder: (_, field) => field,
              onCreateNew: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(calls, 1);

      initialCompleter.complete((
        items: const [_sampleFood],
        total: 1,
        error: null,
      ));
      await tester.pumpAndSettle();
      expect(find.text('Chicken Breast'), findsOneWidget);
    },
  );

  test('time-only edits preserve food and recipe snapshots after source changes', () async {
    final foodRepo = FoodRepository.create();
    final recipeRepo = RecipeRepository.create();
    final macroRepo = MacroTrackingRepository.create();

    final food = (await foodRepo.createFood(
      const FoodInput(
        name: 'Rice',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 130,
        proteinBase: 3,
        carbsBase: 28,
        fatBase: 1,
        portions: [FoodPortionInput(portionName: 'Cup', gramWeight: 150)],
      ),
    )).value;
    final cupId = food.portions.single.id;
    final recipe = (await recipeRepo.createRecipe(
      RecipeInput(
        name: 'Rice Bowl',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: food.id, amount: 100)],
      ),
    )).value;

    final logTime = DateTime(2026, 6, 20, 8, 0);
    final movedTime = DateTime(2026, 6, 20, 12, 30);
    final loggedFood = (await macroRepo.logFoodItem(
      mealType: MealType.breakfast,
      foodId: food.id,
      portionId: cupId,
      amount: 2,
      logTime: logTime,
    )).value;
    final loggedRecipe = (await macroRepo.logRecipe(
      mealType: MealType.lunch,
      recipeId: recipe.id,
      servings: 1,
      logTime: logTime,
    )).value;

    // Modify both source food and source recipe after logging.
    await foodRepo.updateFood(
      food.id,
      const FoodInput(
        name: 'Rice v2',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 500,
        proteinBase: 20,
        carbsBase: 80,
        fatBase: 10,
        portions: [FoodPortionInput(portionName: 'Cup', gramWeight: 200)],
      ),
    );
    await recipeRepo.updateRecipe(
      recipe.id,
      RecipeInput(
        name: 'Rice Bowl v2',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: food.id, amount: 200)],
      ),
    );

    final updatedFood = await macroRepo.updateLoggedFoodItem(
      itemId: loggedFood.items.single.id,
      amount: 2,
      portionId: cupId,
      logTime: movedTime,
    );
    expect(updatedFood.isOk(), isTrue);
    expect(updatedFood.value.totalCalories, loggedFood.totalCalories);
    expect(updatedFood.value.items.single.loggedFoodName, 'Rice');
    expect(updatedFood.value.logTime.toLocal().hour, 12);

    final updatedRecipe = await macroRepo.updateLoggedRecipeItem(
      itemId: loggedRecipe.items.single.id,
      servings: 1,
      logTime: movedTime,
    );
    expect(updatedRecipe.isOk(), isTrue);
    expect(updatedRecipe.value.totalCalories, loggedRecipe.totalCalories);
    expect(
      updatedRecipe.value.items.single.loggedFoodName,
      'Rice Bowl (1 serving)',
    );
    expect(updatedRecipe.value.logTime.toLocal().hour, 12);

    // Omitting logTime succeeds even if stored meal logTime is on another date
    // (simulating a timezone shift).
    final crossDaySave = await macroRepo.updateLoggedFoodItem(
      itemId: loggedFood.items.single.id,
      amount: 2,
      portionId: cupId,
    );
    expect(crossDaySave.isOk(), isTrue);

    // Delete the portion from the food (ON DELETE SET NULL), reload the day,
    // and confirm a time-only edit succeeds while preserving the snapshot.
    final removedPortionResult = await foodRepo.updateFood(
      food.id,
      const FoodInput(
        name: 'Rice v3',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 500,
        proteinBase: 20,
        carbsBase: 80,
        fatBase: 10,
        portions: [],
      ),
    );
    expect(removedPortionResult.isOk(), isTrue);

    final reloadedDay = await macroRepo.getDailyLogByDate(logTime);
    expect(reloadedDay.isOk(), isTrue);
    final refreshedFoodItem = reloadedDay.value.meals
        .expand((m) => m.items)
        .firstWhere((item) => item.id == loggedFood.items.single.id);
    expect(refreshedFoodItem.portionId, isNull);

    final afterDeleteSave = await macroRepo.updateLoggedFoodItem(
      itemId: refreshedFoodItem.id,
      amount: refreshedFoodItem.amount,
      portionId: refreshedFoodItem.portionId,
      logTime: DateTime(2026, 6, 20, 14, 15),
    );
    expect(afterDeleteSave.isOk(), isTrue);
    expect(afterDeleteSave.value.totalCalories, loggedFood.totalCalories);
    expect(afterDeleteSave.value.logTime.toLocal().hour, 14);
    expect(afterDeleteSave.value.logTime.toLocal().minute, 15);
  });

  testWidgets(
    'EditMealLogItemSheet warns on suspected lost portion and omits unchanged logTime',
    (tester) async {
      final food = FoodDto(
        id: 77,
        name: 'Oats',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 100,
        proteinBase: 4,
        carbsBase: 18,
        fatBase: 2,
        isFavorite: false,
        createdBy: CreatedBy.user,
        portions: const [
          FoodPortionDto(
            id: 10,
            foodId: 77,
            portionName: 'Cup',
            gramWeight: 150,
          ),
        ],
      );
      final macroCubit = _TestMacroCubit();
      final foodCubit = _TestFoodCubit([food]);
      final recipeCubit = _TestRecipeCubit(const []);
      addTearDown(macroCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      final meal = MealLogDto(
        id: 1,
        dailyLogId: 1,
        mealType: MealType.breakfast,
        logTime: DateTime(2026, 6, 20, 8, 0),
        totalCalories: 300,
        totalProtein: 12,
        totalCarbs: 54,
        totalFat: 6,
        items: const [
          MealLogItemDto(
            id: 50,
            mealLogId: 1,
            foodId: 77,
            portionId: null,
            amount: 2,
            loggedFoodName: 'Oats',
            loggedCalories: 300,
            loggedProtein: 12,
            loggedCarbs: 54,
            loggedFat: 6,
          ),
        ],
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => EditMealLogItemSheet.show(
                    context,
                    meal: meal,
                    item: meal.items.single,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Shows warning about possibly lost portion unit.
      expect(
        find.byKey(const ValueKey('edit-log-unit-warning')),
        findsOneWidget,
      );

      // Saving without changing amount preserves snapshot and omits logTime.
      final saveBtn = find.byKey(const ValueKey('edit-log-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(macroCubit.updatedFoodItemId, 50);
      expect(macroCubit.updatedFoodAmount, 2);
      expect(macroCubit.updatedFoodPortionId, isNull);
      expect(macroCubit.updatedFoodTime, isNull);

      // Re-open, change amount without confirming unit -> blocked with error.
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('edit-log-amount-input')),
        '3',
      );
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-log-error')), findsOneWidget);

      // Confirm Grams -> allows saving with updated amount and omitted logTime.
      final confirmBtn = find.byKey(
        const ValueKey('edit-log-confirm-grams-btn'),
      );
      await tester.ensureVisible(confirmBtn);
      await tester.tap(confirmBtn);
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(macroCubit.updatedFoodAmount, 3);
      expect(macroCubit.updatedFoodPortionId, isNull);
      expect(macroCubit.updatedFoodTime, isNull);
    },
  );

  testWidgets(
    'EditMealLogItemSheet preview shows saved snapshot for unchanged Food and Recipe quantities and recalculates on change',
    (tester) async {
      final updatedFood = FoodDto(
        id: 88,
        name: 'Chicken',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 165,
        proteinBase: 31,
        carbsBase: 0,
        fatBase: 4,
        isFavorite: false,
        createdBy: CreatedBy.user,
        portions: const [],
      );
      const updatedRecipe = RecipeDto(
        id: 99,
        name: 'Protein Shake',
        servingsYield: 1,
        servingCalories: 400,
        servingProtein: 40,
        servingCarbs: 30,
        servingFat: 10,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );

      final macroCubit = _TestMacroCubit();
      final foodCubit = _TestFoodCubit([updatedFood]);
      final recipeCubit = _TestRecipeCubit([updatedRecipe]);
      addTearDown(macroCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      final foodMeal = MealLogDto(
        id: 10,
        dailyLogId: 1,
        mealType: MealType.lunch,
        logTime: DateTime(2026, 6, 20, 12, 0),
        totalCalories: 120,
        totalProtein: 22,
        totalCarbs: 0,
        totalFat: 3,
        items: const [
          MealLogItemDto(
            id: 101,
            mealLogId: 10,
            foodId: 88,
            portionId: null,
            amount: 100,
            loggedFoodName: 'Chicken',
            loggedCalories: 120,
            loggedProtein: 22,
            loggedCarbs: 0,
            loggedFat: 3,
          ),
        ],
      );
      final recipeMeal = MealLogDto(
        id: 11,
        dailyLogId: 1,
        recipeId: 99,
        mealType: MealType.dinner,
        logTime: DateTime(2026, 6, 20, 19, 0),
        totalCalories: 250,
        totalProtein: 25,
        totalCarbs: 20,
        totalFat: 8,
        items: const [
          MealLogItemDto(
            id: 102,
            mealLogId: 11,
            amount: 1,
            loggedFoodName: 'Protein Shake (1 serving)',
            loggedCalories: 250,
            loggedProtein: 25,
            loggedCarbs: 20,
            loggedFat: 8,
          ),
        ],
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => EditMealLogItemSheet.show(
                        context,
                        meal: foodMeal,
                        item: foodMeal.items.single,
                      ),
                      child: const Text('Open Food'),
                    ),
                    ElevatedButton(
                      onPressed: () => EditMealLogItemSheet.show(
                        context,
                        meal: recipeMeal,
                        item: recipeMeal.items.single,
                      ),
                      child: const Text('Open Recipe'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // Food: shows saved 120 kcal snapshot on open, recalculates to 330 kcal at
      // 200g, and switches back to 120 kcal when returned to 100g.
      await tester.tap(find.text('Open Food'));
      await tester.pumpAndSettle();
      expect(find.text('120 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('edit-log-amount-input')),
        '200',
      );
      await tester.pump();
      expect(find.text('330 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('edit-log-amount-input')),
        '100',
      );
      await tester.pump();
      expect(find.text('120 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Recipe: shows saved 250 kcal snapshot on open, recalculates to 800 kcal
      // at 2 servings, and switches back to 250 kcal when returned to 1 serving.
      await tester.tap(find.text('Open Recipe'));
      await tester.pumpAndSettle();
      expect(find.text('250 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('edit-log-servings-input')),
        '2',
      );
      await tester.pump();
      expect(find.text('800 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('edit-log-servings-input')),
        '1',
      );
      await tester.pump();
      expect(find.text('250 kcal'), findsOneWidget);
      expect(find.text('(Saved snapshot)'), findsOneWidget);
    },
  );

  testWidgets(
    'LogNutritionSearchList dims and disables stale rows during delayed reset, retries failed reset, and appends page 2',
    (tester) async {
      final delayedCompleter = Completer<LogSearchFetchResult<FoodDto>>();
      var tapped = 0;
      var fetchCount = 0;
      var failNextReset = false;

      final page1Items = List.generate(
        20,
        (i) => FoodDto(
          id: i + 1,
          name: 'Food ${i + 1}',
          category: FoodCategory.other,
          servingSizeBaseGrams: 100,
          caloriesBase: 100,
          proteinBase: 10,
          carbsBase: 10,
          fatBase: 2,
          isFavorite: false,
          createdBy: CreatedBy.user,
        ),
      );
      final page2Item = FoodDto(
        id: 21,
        name: 'Food 21',
        category: FoodCategory.other,
        servingSizeBaseGrams: 100,
        caloriesBase: 100,
        proteinBase: 10,
        carbsBase: 10,
        fatBase: 2,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LogNutritionSearchList<FoodDto>(
              searchHint: 'Search foods...',
              searchInputKey: const ValueKey('stale-search'),
              entityName: 'foods',
              errorTitle: 'Error',
              emptyMessage: 'Empty',
              filteredEmptyMessage: 'No matches',
              createButtonLabel: 'Create',
              createButtonKey: const ValueKey('stale-create'),
              hasActiveFilters: false,
              filterReloadVersion: 0,
              fetchPage: (search, limit, offset) async {
                fetchCount++;
                if (search == 'delay') {
                  return delayedCompleter.future;
                }
                if (failNextReset && offset == 0) {
                  failNextReset = false;
                  return (
                    items: null,
                    total: 0,
                    error: const ErrorState(
                      type: 'operationFailure',
                      description: 'Reset failed',
                    ),
                  );
                }
                if (offset == 0) {
                  return (items: page1Items, total: 21, error: null);
                }
                return (items: [page2Item], total: 21, error: null);
              },
              itemBuilder: (_, item) =>
                  ListTile(title: Text(item.name), onTap: () => tapped++),
              headerBuilder: (_, field) => field,
              onCreateNew: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Food 1'), findsOneWidget);
      expect(fetchCount, 1);

      // Typing triggers debounce -> rows immediately become stale (non-tappable).
      await tester.enterText(
        find.byKey(const ValueKey('stale-search')),
        'delay',
      );
      await tester.pump();
      await tester.tap(find.text('Food 1'), warnIfMissed: false);
      expect(tapped, 0);

      // After debounce fires, progress bar is shown while waiting on delayed response.
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        find.byKey(const ValueKey('log-search-updating-bar')),
        findsOneWidget,
      );

      // Fail reset -> error callout + Retry button appear while keeping prior items.
      delayedCompleter.complete((
        items: null,
        total: 0,
        error: const ErrorState(
          type: 'operationFailure',
          description: 'Reset failed',
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Reset failed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('log-search-retry-btn')),
        findsOneWidget,
      );

      // Clear search -> succeeds and restores fresh selectable rows.
      await tester.enterText(find.byKey(const ValueKey('stale-search')), '');
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pumpAndSettle();
      expect(find.text('Reset failed'), findsNothing);
      await tester.tap(find.text('Food 1'));
      expect(tapped, 1);

      // Scroll to bottom -> appends page 2.
      final listFinder = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Food 21'),
        400,
        scrollable: listFinder,
      );
      await tester.pumpAndSettle();
      expect(find.text('Food 21'), findsOneWidget);
    },
  );

  test('legacy grouped meals reject recipe overwrite of food/ambiguous items and split item on time change', () async {
    final foodRepo = FoodRepository.create();
    final recipeRepo = RecipeRepository.create();
    final macroRepo = MacroTrackingRepository.create();

    final food = (await foodRepo.createFood(
      const FoodInput(
        name: 'Legacy Chicken',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 150,
        proteinBase: 30,
        carbsBase: 0,
        fatBase: 3,
        portions: [],
      ),
    )).value;
    final recipe = (await recipeRepo.createRecipe(
      RecipeInput(
        name: 'Legacy Shake',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: food.id, amount: 200)],
      ),
    )).value;

    // Seed a legacy grouped meal at 08:00 containing a food item + a recipe
    // item under one shared parent carrying the recipe's ID.
    final db = await DatabaseHelper().db;
    final logDate = DateTime(2026, 6, 22, 8, 0);
    final numericDate = DateUtilities.getNumericDate(logDate);
    final now = DateUtilities.getNowUtcUnix();
    final dailyLogId = await db.insert(DailyNutritionLog.table, {
      DailyNutritionLogColumns.date.value: numericDate,
      DailyNutritionLogColumns.waterIntakeMl.value: 0,
      DailyNutritionLogColumns.createdAt.value: now,
      DailyNutritionLogColumns.updatedAt.value: now,
    });
    final legacyMealId = await db.insert(MealLog.table, {
      MealLogColumns.dailyLogId.value: dailyLogId,
      MealLogColumns.mealType.value: MealType.lunch.value,
      MealLogColumns.recipeId.value: recipe.id,
      MealLogColumns.logTime.value: DateUtilities.getDateUnix(logDate.toUtc()),
      MealLogColumns.totalCalories.value: 450,
      MealLogColumns.totalProtein.value: 90,
      MealLogColumns.totalCarbs.value: 0,
      MealLogColumns.totalFat.value: 9,
      MealLogColumns.createdAt.value: now,
      MealLogColumns.updatedAt.value: now,
    });
    final foodItemId = await db.insert(MealLogItem.table, {
      MealLogItemColumns.mealLogId.value: legacyMealId,
      MealLogItemColumns.foodId.value: food.id,
      MealLogItemColumns.amount.value: 100,
      MealLogItemColumns.loggedFoodName.value: 'Legacy Chicken',
      MealLogItemColumns.loggedCalories.value: 150,
      MealLogItemColumns.loggedProtein.value: 30,
      MealLogItemColumns.loggedCarbs.value: 0,
      MealLogItemColumns.loggedFat.value: 3,
      MealLogItemColumns.createdAt.value: now,
      MealLogItemColumns.updatedAt.value: now,
    });
    final recipeItemId = await db.insert(MealLogItem.table, {
      MealLogItemColumns.mealLogId.value: legacyMealId,
      MealLogItemColumns.amount.value: 1,
      MealLogItemColumns.loggedFoodName.value: 'Legacy Shake (1 serving)',
      MealLogItemColumns.loggedCalories.value: 300,
      MealLogItemColumns.loggedProtein.value: 60,
      MealLogItemColumns.loggedCarbs.value: 0,
      MealLogItemColumns.loggedFat.value: 6,
      MealLogItemColumns.createdAt.value: now,
      MealLogItemColumns.updatedAt.value: now,
    });

    // R4: Recipe update on a food item fails without mutating SQLite.
    final badFoodAsRecipe = await macroRepo.updateLoggedRecipeItem(
      itemId: foodItemId,
      servings: 2,
    );
    expect(badFoodAsRecipe.isErr(), isTrue);

    // R4: Recipe recalculation on an ambiguous grouped non-food item fails.
    final badGroupedRecipe = await macroRepo.updateLoggedRecipeItem(
      itemId: recipeItemId,
      servings: 2,
    );
    expect(badGroupedRecipe.isErr(), isTrue);

    final beforeSplit = await macroRepo.getDailyLogByDate(logDate);
    expect(beforeSplit.isOk(), isTrue);
    expect(beforeSplit.value.totalCalories, 450);

    // R5: Moving only the food item's time splits it into a new meal at 10:00
    // while leaving the sibling at 08:00 untouched and updating Cubit state.
    final cubit = MacroTrackingCubit(macroTrackingRepository: macroRepo);
    addTearDown(cubit.close);
    await cubit.getDailyLog(logDate);
    final moved = await cubit.updateLoggedFoodItem(
      itemId: foodItemId,
      amount: 100,
      logTime: DateTime(2026, 6, 22, 10, 0),
    );
    expect(moved, isTrue);

    final refreshed = cubit.state.selectedDailyLog!;
    expect(refreshed.totalCalories, 450);
    expect(refreshed.meals.length, 2);

    final movedMeal = refreshed.meals.firstWhere(
      (m) => m.items.any((i) => i.id == foodItemId),
    );
    final siblingMeal = refreshed.meals.firstWhere(
      (m) => m.items.any((i) => i.id == recipeItemId),
    );
    expect(movedMeal.id, isNot(siblingMeal.id));
    expect(movedMeal.recipeId, isNull);
    expect(movedMeal.logTime.toLocal().hour, 10);
    expect(movedMeal.totalCalories, 150);
    expect(siblingMeal.logTime.toLocal().hour, 8);
    expect(siblingMeal.totalCalories, 300);
  });

  testWidgets(
    'EditMealLogItemSheet opens food controls for food item and quick-add for ambiguous item in legacy grouped meal',
    (tester) async {
      final food = FoodDto(
        id: 201,
        name: 'Chicken',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 150,
        proteinBase: 30,
        carbsBase: 0,
        fatBase: 3,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      const recipe = RecipeDto(
        id: 202,
        name: 'Shake',
        servingsYield: 1,
        servingCalories: 300,
        servingProtein: 60,
        servingCarbs: 0,
        servingFat: 6,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      const foodItem = MealLogItemDto(
        id: 301,
        mealLogId: 400,
        foodId: 201,
        amount: 100,
        loggedFoodName: 'Chicken',
        loggedCalories: 150,
        loggedProtein: 30,
        loggedCarbs: 0,
        loggedFat: 3,
      );
      const ambiguousItem = MealLogItemDto(
        id: 302,
        mealLogId: 400,
        amount: 1,
        loggedFoodName: 'Shake (1 serving)',
        loggedCalories: 300,
        loggedProtein: 60,
        loggedCarbs: 0,
        loggedFat: 6,
      );
      final groupedMeal = MealLogDto(
        id: 400,
        dailyLogId: 1,
        recipeId: 202,
        mealType: MealType.lunch,
        logTime: DateTime(2026, 6, 22, 8, 0),
        totalCalories: 450,
        totalProtein: 90,
        totalCarbs: 0,
        totalFat: 9,
        items: const [foodItem, ambiguousItem],
      );

      final macroCubit = _TestMacroCubit();
      final foodCubit = _TestFoodCubit([food]);
      final recipeCubit = _TestRecipeCubit([recipe]);
      addTearDown(macroCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => EditMealLogItemSheet.show(
                        context,
                        meal: groupedMeal,
                        item: foodItem,
                      ),
                      child: const Text('Edit Food'),
                    ),
                    ElevatedButton(
                      onPressed: () => EditMealLogItemSheet.show(
                        context,
                        meal: groupedMeal,
                        item: ambiguousItem,
                      ),
                      child: const Text('Edit Ambiguous'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Edit Food'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('edit-log-amount-input')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Edit Ambiguous'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-log-name-input')), findsOneWidget);
    },
  );

  test('shrinking a legacy multi-recipe meal by split or delete clears parent recipeId and blocks recalculation', () async {
    final foodRepo = FoodRepository.create();
    final recipeRepo = RecipeRepository.create();
    final macroRepo = MacroTrackingRepository.create();

    final baseFood = (await foodRepo.createFood(
      const FoodInput(
        name: 'Base',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 150,
        proteinBase: 10,
        carbsBase: 20,
        fatBase: 3,
        portions: [],
      ),
    )).value;
    final firstBowl = (await recipeRepo.createRecipe(
      RecipeInput(
        name: 'First Bowl',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: baseFood.id, amount: 100)],
      ),
    )).value;
    final secondShake = (await recipeRepo.createRecipe(
      RecipeInput(
        name: 'Second Shake',
        servingsYield: 1,
        items: [RecipeItemInput(foodId: baseFood.id, amount: 200)],
      ),
    )).value;

    Future<({int firstItemId, int secondItemId, DateTime logDate})>
    seedTwoRecipeMeal(DateTime logDate) async {
      final db = await DatabaseHelper().db;
      final now = DateUtilities.getNowUtcUnix();
      final dailyLogId = await db.insert(DailyNutritionLog.table, {
        DailyNutritionLogColumns.date.value: DateUtilities.getNumericDate(
          logDate,
        ),
        DailyNutritionLogColumns.waterIntakeMl.value: 0,
        DailyNutritionLogColumns.createdAt.value: now,
        DailyNutritionLogColumns.updatedAt.value: now,
      });
      final mealId = await db.insert(MealLog.table, {
        MealLogColumns.dailyLogId.value: dailyLogId,
        MealLogColumns.mealType.value: MealType.lunch.value,
        MealLogColumns.recipeId.value: secondShake.id,
        MealLogColumns.logTime.value: DateUtilities.getDateUnix(
          logDate.toUtc(),
        ),
        MealLogColumns.totalCalories.value: 450,
        MealLogColumns.totalProtein.value: 30,
        MealLogColumns.totalCarbs.value: 60,
        MealLogColumns.totalFat.value: 9,
        MealLogColumns.createdAt.value: now,
        MealLogColumns.updatedAt.value: now,
      });
      final firstItemId = await db.insert(MealLogItem.table, {
        MealLogItemColumns.mealLogId.value: mealId,
        MealLogItemColumns.amount.value: 1,
        MealLogItemColumns.loggedFoodName.value: 'First Bowl (1 serving)',
        MealLogItemColumns.loggedCalories.value: 150,
        MealLogItemColumns.loggedProtein.value: 10,
        MealLogItemColumns.loggedCarbs.value: 20,
        MealLogItemColumns.loggedFat.value: 3,
        MealLogItemColumns.createdAt.value: now,
        MealLogItemColumns.updatedAt.value: now,
      });
      final secondItemId = await db.insert(MealLogItem.table, {
        MealLogItemColumns.mealLogId.value: mealId,
        MealLogItemColumns.amount.value: 1,
        MealLogItemColumns.loggedFoodName.value: 'Second Shake (1 serving)',
        MealLogItemColumns.loggedCalories.value: 300,
        MealLogItemColumns.loggedProtein.value: 20,
        MealLogItemColumns.loggedCarbs.value: 40,
        MealLogItemColumns.loggedFat.value: 6,
        MealLogItemColumns.createdAt.value: now,
        MealLogItemColumns.updatedAt.value: now,
      });
      return (
        firstItemId: firstItemId,
        secondItemId: secondItemId,
        logDate: logDate,
      );
    }

    // Case 1: Split Second Shake to 10:00 -> First Bowl's parent loses recipeId.
    final splitCase = await seedTwoRecipeMeal(DateTime(2026, 6, 23, 8, 0));
    final splitResult = await macroRepo.updateQuickFoodItem(
      itemId: splitCase.secondItemId,
      logTime: DateTime(2026, 6, 23, 10, 0),
      input: const QuickFoodLogInput(
        name: 'Second Shake (1 serving)',
        calories: 300,
        protein: 20,
        carbs: 40,
        fat: 6,
      ),
    );
    expect(splitResult.isOk(), isTrue);

    final afterSplit = await macroRepo.getDailyLogByDate(splitCase.logDate);
    final survivingAfterSplit = afterSplit.value.meals.firstWhere(
      (m) => m.items.any((i) => i.id == splitCase.firstItemId),
    );
    expect(survivingAfterSplit.recipeId, isNull);
    expect(survivingAfterSplit.logTime.toLocal().hour, 8);
    expect(
      (await macroRepo.updateLoggedRecipeItem(
        itemId: splitCase.firstItemId,
        servings: 2,
      )).isErr(),
      isTrue,
    );

    // Case 2: Delete Second Shake -> First Bowl's parent loses recipeId in both
    // SQLite and Cubit in-memory state.
    final deleteCase = await seedTwoRecipeMeal(DateTime(2026, 6, 24, 8, 0));
    final cubit = MacroTrackingCubit(macroTrackingRepository: macroRepo);
    addTearDown(cubit.close);
    await cubit.getDailyLog(deleteCase.logDate);
    final deleted = await cubit.deleteMealLogItem(deleteCase.secondItemId);
    expect(deleted, isTrue);

    final cubitMeal = cubit.state.selectedDailyLog!.meals.single;
    expect(cubitMeal.recipeId, isNull);
    expect(cubitMeal.totalCalories, 150);

    final afterDelete = await macroRepo.getDailyLogByDate(deleteCase.logDate);
    final survivingAfterDelete = afterDelete.value.meals.single;
    expect(survivingAfterDelete.recipeId, isNull);
    expect(
      (await macroRepo.updateLoggedRecipeItem(
        itemId: deleteCase.firstItemId,
        servings: 2,
      )).isErr(),
      isTrue,
    );

    // Valid single-item recipe edit remains unaffected.
    final freshRecipe = await macroRepo.logRecipe(
      mealType: MealType.dinner,
      recipeId: firstBowl.id,
      servings: 1,
      logTime: DateTime(2026, 6, 25, 19, 0),
    );
    expect(freshRecipe.isOk(), isTrue);
    final editedFresh = await macroRepo.updateLoggedRecipeItem(
      itemId: freshRecipe.value.items.single.id,
      servings: 2,
    );
    expect(editedFresh.isOk(), isTrue);
    expect(editedFresh.value.totalCalories, 300);
  });

  testWidgets(
    'LogNutritionScreen scrolls header cleanly on short 200% scaled viewport with keyboard open',
    (tester) async {
      final macroCubit = _TestMacroCubit();
      final foodCubit = _TestFoodCubit([_sampleFood]);
      final recipeCubit = _TestRecipeCubit(const []);
      addTearDown(macroCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 480),
                viewInsets: EdgeInsets.only(bottom: 240),
                textScaler: TextScaler.linear(2.0),
              ),
              child: LogNutritionScreen(
                selectedDate: DateTime(2026, 6, 15, 12, 0),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NestedScrollView), findsOneWidget);
      expect(
        find.byKey(const ValueKey('log-food-search-input')),
        findsOneWidget,
      );
    },
  );
}
