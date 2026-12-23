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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/paginated_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/foods_screen.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/macros/screens/log_nutrition_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goal_edit_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goals_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_tracker_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/nutrition_timeline_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_edit_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipes_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_draft_codec.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_list_item_widget.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

FoodDto _sampleFood({
  int id = 1,
  String name = 'Rolled Oats',
  bool isFavorite = false,
  CreatedBy createdBy = CreatedBy.user,
}) {
  return FoodDto(
    id: id,
    name: name,
    category: FoodCategory.grainsAndCereals,
    brand: 'Farm',
    servingSizeBaseGrams: 100,
    caloriesBase: 389,
    proteinBase: 17,
    carbsBase: 66,
    fatBase: 7,
    isFavorite: isFavorite,
    createdBy: createdBy,
    portions: const [
      FoodPortionDto(id: 11, foodId: 1, portionName: 'Cup', gramWeight: 80),
    ],
  );
}

RecipeDto _sampleRecipe({
  int id = 10,
  String name = 'Oats Bowl',
  bool isFavorite = false,
  CreatedBy createdBy = CreatedBy.user,
}) {
  return RecipeDto(
    id: id,
    name: name,
    description: 'Quick breakfast',
    servingsYield: 2,
    servingCalories: 300,
    servingProtein: 15,
    servingCarbs: 45,
    servingFat: 6,
    isFavorite: isFavorite,
    createdBy: createdBy,
    items: const [],
  );
}

MacroGoalDto _sampleGoal({
  int id = 5,
  String name = 'Maintenance Plan',
  bool isActive = true,
}) {
  return MacroGoalDto(
    id: id,
    name: name,
    phase: WeightGoalPhase.maintain,
    goalType: MacroGoalType.flat,
    targetCalories: 14000,
    targetProtein: 1050,
    targetCarbs: 1400,
    targetFat: 455,
    isActive: isActive,
    days: [
      DayMacroGoalDto(
        id: 1,
        weekMacroGoalId: id,
        days: DayOfWeek.values,
        targetCalories: 2000,
        targetProtein: 150,
        targetCarbs: 200,
        targetFat: 65,
        isActive: isActive,
      ),
    ],
  );
}

MealLogDto _sampleMeal({
  required int id,
  required DateTime logTime,
  String name = 'Breakfast Oats',
}) {
  return MealLogDto(
    id: id,
    dailyLogId: 1,
    mealType: MealType.breakfast,
    logTime: logTime,
    totalCalories: 350,
    totalProtein: 15,
    totalCarbs: 55,
    totalFat: 7,
    items: [
      MealLogItemDto(
        id: id * 10,
        mealLogId: id,
        loggedFoodName: name,
        amount: 100,
        loggedCalories: 350,
        loggedProtein: 15,
        loggedCarbs: 55,
        loggedFat: 7,
      ),
    ],
  );
}

class _FakeFoodCubit extends FoodCubit {
  bool shouldFail = false;
  int favoriteToggleCalls = 0;
  int duplicateCalls = 0;
  int createCalls = 0;

  _FakeFoodCubit({FoodDto? selectedFood, List<FoodDto> foods = const []})
    : super(foodRepository: FoodRepository.create()) {
    emit(
      state.copyWith(
        foods: foods,
        selectedFood: Nullable(selectedFood),
        foodPagination: state.foodPagination.copyWith(total: foods.length),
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
  }) async {}

  @override
  Future<({PaginatedDto<FoodDto, Food>? page, ErrorState? error})>
  searchFoodsPage({
    String? search,
    FoodCategory? category,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async => (
    page: PaginatedDto<FoodDto, Food>(
      data: offset == 0 ? state.foods : const [],
      total: state.foods.length,
      limit: limit,
      offset: offset,
    ),
    error: null,
  );

  @override
  Future<void> getFood(int id) async {
    final found = state.foods.where((f) => f.id == id).firstOrNull;
    if (found != null) {
      emit(state.copyWith(selectedFood: Nullable(found)));
    }
  }

  @override
  Future<bool> createFood(
    FoodInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    createCalls++;
    if (shouldFail) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create food',
            ),
          ),
        ),
      );
      return false;
    }
    if (draftScope != null && draftScope.isNotEmpty) {
      await EditorDraftDao().delete(draftScope);
    }
    final created = _sampleFood(id: 99, name: input.name);
    emit(
      state.copyWith(
        foods: [created, ...state.foods],
        selectedFood: Nullable(created),
        foodPagination: state.foodPagination.copyWith(
          total: state.foods.length + 1,
        ),
        error: const Nullable(null),
      ),
    );
    return true;
  }

  @override
  Future<DuplicateEntityOutcome<FoodDto>> duplicateFood(
    int id, {
    String? name,
  }) async {
    duplicateCalls++;
    final copy = _sampleFood(id: 77, name: name ?? '(Duplicated) Rolled Oats');
    emit(
      state.copyWith(
        foods: [copy, ...state.foods],
        selectedFood: Nullable(copy),
        foodPagination: state.foodPagination.copyWith(
          total: state.foods.length + 1,
        ),
      ),
    );
    return (value: copy, errorMessage: null);
  }

  @override
  Future<bool> toggleFavorite(int id) async {
    favoriteToggleCalls++;
    final current = state.selectedFood;
    if (current != null && current.id == id) {
      final toggled = current.copyWith(isFavorite: !current.isFavorite);
      emit(
        state.copyWith(
          selectedFood: Nullable(toggled),
          foods: [for (final f in state.foods) f.id == id ? toggled : f],
        ),
      );
      return true;
    }
    return false;
  }
}

class _FakeRecipeCubit extends RecipeCubit {
  bool shouldFail = false;
  int favoriteToggleCalls = 0;
  int duplicateCalls = 0;

  _FakeRecipeCubit({
    RecipeDto? selectedRecipe,
    List<RecipeDto> recipes = const [],
  }) : super(recipeRepository: RecipeRepository.create()) {
    emit(
      state.copyWith(
        recipes: recipes,
        selectedRecipe: Nullable(selectedRecipe),
        recipePagination: state.recipePagination.copyWith(
          total: recipes.length,
        ),
      ),
    );
  }

  @override
  Future<void> getRecipes({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {}

  @override
  Future<({PaginatedDto<RecipeDto, Recipe>? page, ErrorState? error})>
  searchRecipesPage({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async => (
    page: PaginatedDto<RecipeDto, Recipe>(
      data: offset == 0 ? state.recipes : const [],
      total: state.recipes.length,
      limit: limit,
      offset: offset,
    ),
    error: null,
  );

  @override
  Future<void> getRecipe(int id) async {
    final found = state.recipes.where((r) => r.id == id).firstOrNull;
    if (found != null) {
      emit(state.copyWith(selectedRecipe: Nullable(found)));
    }
  }

  @override
  Future<bool> updateRecipe(
    int id,
    RecipeInput input, {
    String? draftScope,
  }) async {
    if (shouldFail) return false;
    final updated = _sampleRecipe(id: id, name: input.name);
    emit(
      state.copyWith(
        selectedRecipe: Nullable(updated),
        recipes: [for (final r in state.recipes) r.id == id ? updated : r],
      ),
    );
    return true;
  }

  @override
  Future<DuplicateEntityOutcome<RecipeDto>> duplicateRecipe(
    int id, {
    String? name,
  }) async {
    duplicateCalls++;
    final copy = _sampleRecipe(id: 88, name: name ?? '(Duplicated) Oats Bowl');
    emit(
      state.copyWith(
        recipes: [copy, ...state.recipes],
        selectedRecipe: Nullable(copy),
        recipePagination: state.recipePagination.copyWith(
          total: state.recipes.length + 1,
        ),
      ),
    );
    return (value: copy, errorMessage: null);
  }

  @override
  Future<bool> toggleFavorite(int id) async {
    favoriteToggleCalls++;
    final current = state.selectedRecipe;
    if (current != null && current.id == id) {
      final toggled = current.copyWith(isFavorite: !current.isFavorite);
      emit(
        state.copyWith(
          selectedRecipe: Nullable(toggled),
          recipes: [for (final r in state.recipes) r.id == id ? toggled : r],
        ),
      );
      return true;
    }
    return false;
  }
}

class _FakeMacroTrackingCubit extends MacroTrackingCubit {
  bool shouldFailLog = false;
  bool shouldFailGoalSave = false;

  _FakeMacroTrackingCubit({
    MacroGoalDto? activeGoal,
    List<MacroGoalDto> goalHistory = const [],
  }) : super(macroTrackingRepository: MacroTrackingRepository.create()) {
    emit(
      state.copyWith(
        activeGoal: Nullable(activeGoal),
        goalHistory: goalHistory,
        hasLoadedActiveGoal: true,
        hasLoadedGoalHistory: true,
        isLoadingActiveGoal: false,
        isLoadingGoalHistory: false,
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> getActiveMacroGoal() async {}

  @override
  Future<void> getMacroGoals({int limit = 20, int offset = 0}) async {}

  @override
  Future<void> getDailyLog(DateTime date) async {}

  @override
  Future<bool> logRecipe({
    DateTime? logTime,
    required MealType mealType,
    required int recipeId,
    int servings = 1,
    void Function(MealLogDto savedMeal)? onSaved,
  }) async {
    if (shouldFailLog) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Could not log recipe. Please try again.',
            ),
          ),
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Future<MacroGoalDto?> getMacroGoal(int id) async {
    if (state.activeGoal?.id == id) return state.activeGoal;
    return state.goalHistory.where((g) => g.id == id).firstOrNull;
  }

  @override
  Future<MacroGoalSaveStatus> createMacroGoal(
    WeekMacroGoalInput input, {
    String? draftScope,
  }) async {
    if (shouldFailGoalSave) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to save macro goal',
            ),
          ),
        ),
      );
      return MacroGoalSaveStatus.failed;
    }
    final created = _sampleGoal(id: 42, name: input.name ?? 'Goal');
    emit(
      state.copyWith(
        activeGoal: Nullable(created),
        goalHistory: [created, ...state.goalHistory],
        error: const Nullable(null),
      ),
    );
    return MacroGoalSaveStatus.saved;
  }

  @override
  Future<bool> logFoodItem({
    required int foodId,
    int? portionId,
    required int amount,
    required MealType mealType,
    DateTime? logTime,
    void Function(MealLogDto savedMeal)? onSaved,
  }) async {
    if (shouldFailLog) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to log food',
            ),
          ),
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Future<bool> logQuickFood(
    QuickFoodLogInput input, {
    DateTime? logTime,
    MealType mealType = MealType.snack,
    void Function(MealLogDto savedMeal)? onSaved,
  }) async {
    if (shouldFailLog) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to quick add food',
            ),
          ),
        ),
      );
      return false;
    }
    return true;
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxTicks = 40,
  bool settle = true,
}) async {
  for (var i = 0; i < maxTicks; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      break;
    }
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _flushRealAsync(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  testWidgets(
    'FoodEditScreen autosaves draft, shows UnpublishedEditors on FoodsScreen, and resumes draft',
    (tester) async {
      final draftRepo = EditorDraftRepository();
      final draftCubit = EditorDraftCubit(draftRepo);
      final foodCubit = _FakeFoodCubit();
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);

      final router = GoRouter(
        initialLocation: Routes.foods.name,
        routes: [
          GoRoute(
            path: Routes.foods.name,
            name: Routes.foods.name,
            builder: (_, _) => const FoodsScreen(),
          ),
          GoRoute(
            path: Routes.foodCreate.name,
            name: Routes.foodCreate.name,
            builder: (_, state) => FoodEditScreen.create(
              draftScope: state.uri.queryParameters['draftScope'],
            ),
          ),
          GoRoute(
            path: Routes.foodDetails.name,
            name: Routes.foodDetails.name,
            builder: (_, state) => FoodDetailsScreen(
              foodId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Open create screen via FAB.
      await tester.tap(find.byType(AppFab));
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Draft Quinoa',
      );
      // Wait for debounce autosave to persist.
      await tester.pump(const Duration(milliseconds: 500));

      // Leave and keep draft.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('KEEP DRAFT AND LEAVE'), findsOneWidget);
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await _pumpUntilFound(tester, find.textContaining('DRAFT QUINOA'));

      expect(find.byType(FoodsScreen), findsOneWidget);
      expect(find.byType(UnpublishedEditors), findsOneWidget);

      final drafts = await tester.runAsync(
        () => draftRepo.listUnpublishedDrafts(['food']),
      );
      expect(drafts?.isOk(), isTrue);
      expect(drafts?.value, hasLength(1));

      // Tap unpublished draft to resume.
      await tester.tap(find.textContaining('DRAFT QUINOA').first);
      await _pumpUntilFound(tester, find.text('Draft Quinoa'));
      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Draft Quinoa'), findsOneWidget);

      // Save clears draft.
      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await _pumpUntilFound(tester, find.byType(FoodDetailsScreen));
      final remaining = await tester.runAsync(
        () => draftRepo.listUnpublishedDrafts(['food']),
      );
      expect(remaining?.value, isEmpty);
      expect(foodCubit.createCalls, 1);
    },
  );

  testWidgets(
    'RecipeEditScreen.edit prompts Resume or Discard when a matching draft exists',
    (tester) async {
      final existing = _sampleRecipe(id: 55, name: 'Protein Pancakes');
      final base = RecipeDraftSnapshot.fromRecipe(existing);
      final modified = RecipeDraftSnapshot(
        name: 'Pancakes Draft',
        description: base.description,
        servingsYield: base.servingsYield,
        items: base.items,
      );
      final draftRepo = EditorDraftRepository();
      await tester.runAsync(
        () => draftRepo.write(
          'recipe:edit:55',
          modified.encodeDraftEnvelope(base: base.baseFingerprint()),
        ),
      );

      final draftCubit = EditorDraftCubit(draftRepo);
      final recipeCubit = _FakeRecipeCubit(
        selectedRecipe: existing,
        recipes: [existing],
      );
      final foodCubit = _FakeFoodCubit(foods: [_sampleFood()]);
      addTearDown(draftCubit.close);
      addTearDown(recipeCubit.close);
      addTearDown(foodCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
          ],
          child: const MaterialApp(home: RecipeEditScreen.edit(recipeId: 55)),
        ),
      );
      await _pumpUntilFound(
        tester,
        find.text('Unsaved draft found'),
        settle: false,
      );
      expect(find.text('RESUME'), findsOneWidget);
      expect(find.text('DISCARD'), findsOneWidget);

      await tester.tap(find.text('RESUME'));
      await tester.pumpAndSettle();
      expect(find.text('Pancakes Draft'), findsOneWidget);
    },
  );

  testWidgets(
    'MacroGoalEditScreen autosaves draft, shows UnpublishedEditors on MacroGoalsScreen, and discards draft',
    (tester) async {
      final draftRepo = EditorDraftRepository();
      final draftCubit = EditorDraftCubit(draftRepo);
      final macroCubit = _FakeMacroTrackingCubit();
      addTearDown(draftCubit.close);
      addTearDown(macroCubit.close);

      final router = GoRouter(
        initialLocation: Routes.macroGoals.name,
        routes: [
          GoRoute(
            path: Routes.macroGoals.name,
            name: Routes.macroGoals.name,
            builder: (_, _) => const MacroGoalsScreen(),
          ),
          GoRoute(
            path: Routes.macroGoalCreate.name,
            name: Routes.macroGoalCreate.name,
            builder: (_, state) => MacroGoalEditScreen.create(
              draftScope: state.uri.queryParameters['draftScope'],
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Open create screen via EmptyActiveMacroGoal button.
      await tester.tap(find.text('CREATE A MACRO GOAL'));
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      expect(find.byType(MacroGoalEditScreen), findsOneWidget);

      final nameField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.labelText?.contains('Goal Name') ?? false),
      );
      await tester.enterText(nameField, 'Bulk Draft Goal');
      await tester.pump(const Duration(milliseconds: 500));

      // Leave and keep draft.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await _pumpUntilFound(tester, find.textContaining('BULK DRAFT GOAL'));

      expect(find.byType(MacroGoalsScreen), findsOneWidget);
      expect(find.byType(UnpublishedEditors), findsOneWidget);

      // Re-open draft and discard.
      await tester.tap(find.textContaining('BULK DRAFT GOAL').first);
      await _pumpUntilFound(tester, find.text('Bulk Draft Goal'));
      expect(find.text('Bulk Draft Goal'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISCARD'));
      await _pumpUntilFound(tester, find.byType(MacroGoalsScreen));
      await tester.pumpAndSettle();
      await _flushRealAsync(tester);
      await tester.pumpAndSettle();
      await _flushRealAsync(tester);

      final remaining = await tester.runAsync(
        () => draftRepo.listUnpublishedDrafts(['macro_goal']),
      );
      expect(remaining?.value, isEmpty);
    },
  );

  testWidgets(
    'FoodsScreen and RecipesScreen remove inline favorite hearts and show collapsible filters',
    (tester) async {
      final food = _sampleFood(id: 1, name: 'Banana', isFavorite: true);
      final recipe = _sampleRecipe(id: 2, name: 'Smoothie', isFavorite: true);
      final draftCubit = EditorDraftCubit(EditorDraftRepository());
      final foodCubit = _FakeFoodCubit(foods: [food]);
      final recipeCubit = _FakeRecipeCubit(recipes: [recipe]);
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
          ],
          child: const MaterialApp(home: FoodsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await _flushRealAsync(tester);

      expect(find.byType(FoodListItemWidget), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FoodListItemWidget),
          matching: find.byIcon(Icons.favorite),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(FoodListItemWidget),
          matching: find.byIcon(Icons.favorite_border),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('foods-filters-toggle')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: const MaterialApp(home: RecipesScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await _flushRealAsync(tester);

      expect(find.byType(RecipeListItemWidget), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RecipeListItemWidget),
          matching: find.byIcon(Icons.favorite),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(RecipeListItemWidget),
          matching: find.byIcon(Icons.favorite_border),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('search-favorite-filters-toggle')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FoodDetailsScreen and RecipeDetailsScreen support Duplicate pushReplacement and detail favorite toggle',
    (tester) async {
      final food = _sampleFood(id: 1, name: 'Rolled Oats');
      final recipe = _sampleRecipe(id: 10, name: 'Oats Bowl');
      final foodCubit = _FakeFoodCubit(selectedFood: food, foods: [food]);
      final recipeCubit = _FakeRecipeCubit(
        selectedRecipe: recipe,
        recipes: [recipe],
      );
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      final foodRouter = GoRouter(
        initialLocation: FoodDetailsScreen.location(1),
        routes: [
          GoRoute(
            path: Routes.foodDetails.name,
            name: Routes.foodDetails.name,
            builder: (_, state) => FoodDetailsScreen(
              foodId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        BlocProvider<FoodCubit>.value(
          value: foodCubit,
          child: MaterialApp.router(routerConfig: foodRouter),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(foodCubit.favoriteToggleCalls, 1);

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pumpAndSettle();
      expect(find.text('Duplicate Food'), findsOneWidget);
      await tester.tap(find.text('DUPLICATE').last);
      await tester.pumpAndSettle();
      expect(foodCubit.duplicateCalls, 1);
      expect(foodRouter.state.uri.toString(), FoodDetailsScreen.location(77));

      final recipeRouter = GoRouter(
        initialLocation: RecipeDetailsScreen.location(10),
        routes: [
          GoRoute(
            path: Routes.recipeDetails.name,
            name: Routes.recipeDetails.name,
            builder: (_, state) => RecipeDetailsScreen(
              recipeId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        BlocProvider<RecipeCubit>.value(
          value: recipeCubit,
          child: MaterialApp.router(routerConfig: recipeRouter),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(recipeCubit.favoriteToggleCalls, 1);

      await tester.tap(find.byIcon(Icons.copy));
      await tester.pumpAndSettle();
      expect(find.text('Duplicate Recipe'), findsOneWidget);
      await tester.tap(find.text('DUPLICATE').last);
      await tester.pumpAndSettle();
      expect(recipeCubit.duplicateCalls, 1);
      expect(
        recipeRouter.state.uri.toString(),
        RecipeDetailsScreen.location(88),
      );
    },
  );

  testWidgets(
    'LogNutritionScreen guards dirty close on Quick Add and shows inline AppCallout errors in sheets and Quick Add',
    (tester) async {
      final food = _sampleFood(id: 1, name: 'Rolled Oats');
      final recipe = _sampleRecipe(id: 10, name: 'Oats Bowl');
      final foodCubit = _FakeFoodCubit(foods: [food]);
      final recipeCubit = _FakeRecipeCubit(recipes: [recipe]);
      final macroCubit = _FakeMacroTrackingCubit()..shouldFailLog = true;
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);
      addTearDown(macroCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
            BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: AppElevatedButton(
                    label: 'Open Log',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => LogNutritionScreen(
                          selectedDate: DateTime(2026, 6, 15),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Clean close dismisses immediately.
      await tester.tap(find.text('OPEN LOG'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-nutrition-done-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(LogNutritionScreen), findsNothing);

      // Food tab: tap food -> bottom sheet inline error on failed save.
      await tester.tap(find.text('OPEN LOG'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-food-item-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('log-food-error')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Recipe tab: tap recipe -> bottom sheet inline error on failed save.
      await tester.tap(find.text('Recipe'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-recipe-item-10')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('log-recipe-confirm-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('log-recipe-error')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Quick Add tab: dirty close guard + inline AppCallout on error.
      await tester.tap(find.text('Quick Add'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-name-input')),
        'Snack Bar',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-protein-input')),
        '10',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-carbs-input')),
        '25',
      );
      await tester.enterText(
        find.byKey(const ValueKey('quick-add-fat-input')),
        '8',
      );
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('quick-add-confirm-btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-add-confirm-btn')));
      await tester.pumpAndSettle();
      expect(find.byType(AppCallout), findsOneWidget);
      expect(
        find.text('Could not save this entry. Please try again.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('log-nutrition-done-btn')));
      await tester.pumpAndSettle();
      expect(find.text('DISCARD CHANGES?'), findsOneWidget);
      await tester.tap(find.text('DISCARD'));
      await tester.pumpAndSettle();
      expect(find.byType(LogNutritionScreen), findsNothing);
    },
  );

  testWidgets(
    'NutritionTimelineWidget defaults to compact view, shows empty state on past day, and toggles 24h',
    (tester) async {
      final today = DateTime(2026, 6, 15, 14, 30);
      final meals = [_sampleMeal(id: 1, logTime: DateTime(2026, 6, 15, 8, 15))];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionTimelineWidget(
                meals: meals,
                selectedDate: today,
                now: () => today,
                onAdd: (_) {},
                onDelete: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nutrition-hour-8')), findsOneWidget);
      expect(find.byKey(const ValueKey('nutrition-hour-14')), findsOneWidget);
      expect(find.byKey(const ValueKey('nutrition-hour-3')), findsNothing);
      expect(find.text('Show all 24h'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('nutrition-timeline-toggle-hours')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nutrition-hour-3')), findsOneWidget);
      expect(find.text('Hide empty'), findsOneWidget);

      // Past day with no meals shows empty state.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: NutritionTimelineWidget(
                meals: const [],
                selectedDate: DateTime(2026, 6, 10),
                now: () => today,
                onAdd: (_) {},
                onDelete: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No meals logged for this day'), findsOneWidget);
    },
  );

  testWidgets(
    'Phase 4 screens and LogNutritionScreen render without overflow at 320px width and 200% text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final food = _sampleFood(id: 1, name: 'Rolled Oats');
      final recipe = _sampleRecipe(id: 10, name: 'Oats Bowl');
      final goal = _sampleGoal(id: 5);
      final draftCubit = EditorDraftCubit(EditorDraftRepository());
      final foodCubit = _FakeFoodCubit(selectedFood: food, foods: [food]);
      final recipeCubit = _FakeRecipeCubit(
        selectedRecipe: recipe,
        recipes: [recipe],
      );
      final macroCubit = _FakeMacroTrackingCubit(
        activeGoal: goal,
        goalHistory: [goal],
      );
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);
      addTearDown(macroCubit.close);

      Widget wrap(Widget child) => MultiBlocProvider(
        providers: [
          BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          BlocProvider<FoodCubit>.value(value: foodCubit),
          BlocProvider<RecipeCubit>.value(value: recipeCubit),
          BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
        ],
        child: MaterialApp(
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: inner!,
          ),
          home: child,
        ),
      );

      for (final screen in <Widget>[
        const FoodEditScreen.create(),
        const RecipeEditScreen.create(),
        const MacroGoalEditScreen.create(),
        const MacroTrackerScreen(),
        LogNutritionScreen(selectedDate: DateTime(2026, 6, 15)),
      ]) {
        await tester.pumpWidget(wrap(screen));
        await _flushRealAsync(tester);
        await tester.pump(const Duration(milliseconds: 200));
        await _flushRealAsync(tester);
        expect(tester.takeException(), isNull, reason: 'Overflow in $screen');
      }
    },
  );

  testWidgets(
    'FoodEditScreen.edit shows AppSkeleton on cold load instead of flashing AppEntityErrorScreen',
    (tester) async {
      final draftCubit = EditorDraftCubit(EditorDraftRepository());
      final foodCubit = _FakeFoodCubit();
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
          ],
          child: const MaterialApp(home: FoodEditScreen.edit(foodId: 999)),
        ),
      );

      // Frame 1 before post-frame fetch completes must show loading skeleton.
      expect(find.byType(AppSkeleton), findsOneWidget);
      expect(find.byType(AppEntityErrorScreen), findsNothing);

      // After post-frame fetch completes with no match, shows not-found screen.
      await tester.pump();
      await tester.pump();
      await _flushRealAsync(tester);
      expect(find.byType(AppEntityErrorScreen), findsOneWidget);
    },
  );
}
