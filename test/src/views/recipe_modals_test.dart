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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/app_modal.dart';
import 'package:myfitnesstale/src/ui/core/widgets/mutation_buttons.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipes_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/create_recipe_modal.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/edit_recipe_modal.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _FakeFoodCubit extends FoodCubit {
  _FakeFoodCubit(List<FoodDto> foods)
    : super(foodRepository: FoodRepository.create()) {
    emit(
      state.copyWith(
        foods: foods,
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
}

class _FakeRecipeCubit extends RecipeCubit {
  final bool shouldFail;
  final Completer<bool>? submitCompleter;
  final List<RecipeInput> createdInputs = [];
  final List<(int, RecipeInput)> updatedCalls = [];

  _FakeRecipeCubit({
    this.shouldFail = false,
    this.submitCompleter,
    RecipeDto? initialRecipe,
  }) : super(recipeRepository: RecipeRepository.create()) {
    if (initialRecipe != null) {
      emit(
        state.copyWith(
          recipes: [initialRecipe],
          recipePagination: state.recipePagination.copyWith(total: 1),
          selectedRecipe: Nullable(initialRecipe),
        ),
      );
    }
  }

  @override
  Future<void> getRecipes({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {}

  @override
  Future<void> getRecipe(int id) async {}

  @override
  Future<bool> createRecipe(
    RecipeInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    createdInputs.add(input);
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final succeeded = submitCompleter != null
        ? await submitCompleter!.future
        : !shouldFail;
    if (!succeeded) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to create recipe',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final created = RecipeDto(
      id: 99,
      name: input.name,
      description: input.description.value,
      servingsYield: input.servingsYield,
      servingCalories: 350,
      servingProtein: 20,
      servingCarbs: 40,
      servingFat: 10,
      isFavorite: false,
      createdBy: createdBy,
      items: [
        for (var i = 0; i < input.items.length; i++)
          RecipeItemDto(
            id: i + 1,
            recipeId: 99,
            foodId: input.items[i].foodId,
            portionId: input.items[i].portionId,
            amount: input.items[i].amount,
            totalCalories: 350,
            totalProtein: 20,
            totalCarbs: 40,
            totalFat: 10,
            foodName: 'Rolled Oats',
          ),
      ],
    );

    emit(
      state.copyWith(
        recipes: [created, ...state.recipes],
        selectedRecipe: Nullable(created),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  @override
  Future<bool> updateRecipe(int id, RecipeInput input) async {
    updatedCalls.add((id, input));
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final succeeded = submitCompleter != null
        ? await submitCompleter!.future
        : !shouldFail;
    if (!succeeded) {
      emit(
        state.copyWith(
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to update recipe',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final existing = state.selectedRecipe;
    final updated = RecipeDto(
      id: id,
      name: input.name,
      description: input.description.value,
      servingsYield: input.servingsYield,
      servingCalories: 350,
      servingProtein: 20,
      servingCarbs: 40,
      servingFat: 10,
      isFavorite: existing?.isFavorite ?? false,
      createdBy: existing?.createdBy ?? CreatedBy.user,
      items: [
        for (var i = 0; i < input.items.length; i++)
          RecipeItemDto(
            id: i + 1,
            recipeId: id,
            foodId: input.items[i].foodId,
            portionId: input.items[i].portionId,
            amount: input.items[i].amount,
            totalCalories: 350,
            totalProtein: 20,
            totalCarbs: 40,
            totalFat: 10,
            foodName: 'Rolled Oats',
          ),
      ],
    );

    emit(
      state.copyWith(
        recipes: [for (final r in state.recipes) r.id == id ? updated : r],
        selectedRecipe: Nullable(updated),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }
}

FoodDto _buildFood({int id = 1, String name = 'Rolled Oats'}) {
  return FoodDto(
    id: id,
    name: name,
    category: FoodCategory.grainsAndCereals,
    servingSizeBaseGrams: 50,
    caloriesBase: 190,
    proteinBase: 6,
    carbsBase: 32,
    fatBase: 3,
    isFavorite: false,
    createdBy: CreatedBy.user,
    portions: [
      FoodPortionDto(id: 10, foodId: id, portionName: '1 cup', gramWeight: 80),
    ],
  );
}

RecipeDto _buildRecipe({
  int id = 1,
  String name = 'Overnight Oats',
  CreatedBy createdBy = CreatedBy.user,
}) {
  return RecipeDto(
    id: id,
    name: name,
    description: 'Quick breakfast',
    servingsYield: 2,
    servingCalories: 190,
    servingProtein: 6,
    servingCarbs: 32,
    servingFat: 3,
    isFavorite: true,
    createdBy: createdBy,
    items: [
      RecipeItemDto(
        id: 1,
        recipeId: id,
        foodId: 1,
        portionId: 10,
        amount: 2,
        totalCalories: 380,
        totalProtein: 12,
        totalCarbs: 64,
        totalFat: 6,
        foodName: 'Rolled Oats',
        portionName: '1 cup',
      ),
    ],
  );
}

Widget _buildApp(RecipeCubit recipeCubit, FoodCubit foodCubit, Widget home) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<RecipeCubit>.value(value: recipeCubit),
      BlocProvider<FoodCubit>.value(value: foodCubit),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        routes: [GoRoute(path: '/', builder: (_, _) => home)],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'RecipesScreen FAB opens CreateRecipeModal, validates inline, creates recipe, and closes modal',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipeCubit = _FakeRecipeCubit();
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(recipeCubit, foodCubit, const RecipesScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await tester.pumpAndSettle();

      expect(find.byType(CreateRecipeModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Berry Oats',
      );
      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-servings-input')),
        '2',
      );

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Shows inline validation inside modal when no ingredients were added.
      expect(
        find.byKey(const ValueKey('recipe-form-ingredients-error')),
        findsOneWidget,
      );
      expect(recipeCubit.createdInputs, isEmpty);
      expect(find.byType(CreateRecipeModal), findsOneWidget);

      final addIngredientBtn = find.byKey(
        const ValueKey('recipe-form-add-item-btn'),
      );
      await tester.ensureVisible(addIngredientBtn);
      await tester.tap(addIngredientBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('recipe-form-ingredients-error')),
        findsNothing,
      );

      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.createdInputs, hasLength(1));
      expect(recipeCubit.createdInputs.first.name, 'Berry Oats');
      expect(recipeCubit.createdInputs.first.servingsYield, 2);
      expect(recipeCubit.createdInputs.first.items, hasLength(1));
      expect(recipeCubit.createdInputs.first.items.first.foodId, 1);
      expect(recipeCubit.createdInputs.first.items.first.amount, 100);
      expect(find.byType(CreateRecipeModal), findsNothing);
    },
  );

  testWidgets(
    'Failed recipe creation keeps CreateRecipeModal open and displays error',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipeCubit = _FakeRecipeCubit(shouldFail: true);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(recipeCubit, foodCubit, const RecipesScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await tester.pumpAndSettle();

      expect(find.byType(CreateRecipeModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Failing Recipe',
      );
      final addIngredientBtn = find.byKey(
        const ValueKey('recipe-form-add-item-btn'),
      );
      await tester.ensureVisible(addIngredientBtn);
      await tester.tap(addIngredientBtn);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.createdInputs, hasLength(1));
      expect(find.byType(CreateRecipeModal), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CreateRecipeModal),
          matching: find.byKey(const ValueKey('create-recipe-submit-error')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CreateRecipeModal),
          matching: find.text('Failed to create recipe'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'RecipeDetailsScreen edit button opens EditRecipeModal, updates recipe, and closes modal',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipe = _buildRecipe(id: 7, name: 'Overnight Oats');
      final recipeCubit = _FakeRecipeCubit(initialRecipe: recipe);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(
          recipeCubit,
          foodCubit,
          const RecipeDetailsScreen(recipeId: 7),
        ),
      );
      await tester.pumpAndSettle();

      final mutationButtons = find.byType(MutationButtons);
      await tester.ensureVisible(mutationButtons);
      await tester.pumpAndSettle();
      final editButton = find.descendant(
        of: mutationButtons,
        matching: find.text('EDIT'),
      );
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(EditRecipeModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Warm Porridge',
      );
      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-item-amount-0')),
        '3',
      );

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.updatedCalls, hasLength(1));
      final (updatedId, input) = recipeCubit.updatedCalls.first;
      expect(updatedId, 7);
      expect(input.name, 'Warm Porridge');
      expect(input.servingsYield, 2);
      expect(input.items, hasLength(1));
      expect(input.items.first.foodId, 1);
      expect(input.items.first.portionId, 10);
      expect(input.items.first.amount, 3);
      expect(find.byType(EditRecipeModal), findsNothing);
      expect(find.textContaining('WARM PORRIDGE'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed recipe update keeps EditRecipeModal open and displays error',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipe = _buildRecipe(id: 8, name: 'Protein Shake');
      final recipeCubit = _FakeRecipeCubit(
        shouldFail: true,
        initialRecipe: recipe,
      );
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(
          recipeCubit,
          foodCubit,
          const RecipeDetailsScreen(recipeId: 8),
        ),
      );
      await tester.pumpAndSettle();

      final mutationButtons = find.byType(MutationButtons);
      await tester.ensureVisible(mutationButtons);
      await tester.pumpAndSettle();
      final editButton = find.descendant(
        of: mutationButtons,
        matching: find.text('EDIT'),
      );
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(EditRecipeModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Double Protein Shake',
      );

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.updatedCalls, hasLength(1));
      expect(find.byType(EditRecipeModal), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EditRecipeModal),
          matching: find.byKey(const ValueKey('edit-recipe-submit-error')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(EditRecipeModal),
          matching: find.text('Failed to update recipe'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'RecipeDetailsScreen hides MutationButtons for system-authored recipe',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipe = _buildRecipe(
        id: 9,
        name: 'System Oatmeal',
        createdBy: CreatedBy.system,
      );
      final recipeCubit = _FakeRecipeCubit(initialRecipe: recipe);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(
          recipeCubit,
          foodCubit,
          const RecipeDetailsScreen(recipeId: 9),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MutationButtons), findsNothing);
      expect(
        find.text(
          'This is a system-provided recipe. It cannot be edited or deleted.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Retrying failed recipe creation with same error displays snackbar again',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipeCubit = _FakeRecipeCubit(shouldFail: true);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(recipeCubit, foodCubit, const RecipesScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Failing Recipe',
      );
      final addIngredientBtn = find.byKey(
        const ValueKey('recipe-form-add-item-btn'),
      );
      await tester.ensureVisible(addIngredientBtn);
      await tester.tap(addIngredientBtn);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Failed to create recipe'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CreateRecipeModal),
          matching: find.byKey(const ValueKey('create-recipe-submit-error')),
        ),
        findsOneWidget,
      );

      ScaffoldMessenger.of(tester.element(find.byType(RecipesScreen)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.createdInputs, hasLength(2));
      expect(find.byType(CreateRecipeModal), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Failed to create recipe'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CreateRecipeModal),
          matching: find.byKey(const ValueKey('create-recipe-submit-error')),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Retrying failed recipe update with same error displays snackbar again',
    (tester) async {
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipe = _buildRecipe(id: 12, name: 'Protein Shake');
      final recipeCubit = _FakeRecipeCubit(
        shouldFail: true,
        initialRecipe: recipe,
      );
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(
          recipeCubit,
          foodCubit,
          const RecipeDetailsScreen(recipeId: 12),
        ),
      );
      await tester.pumpAndSettle();

      final mutationButtons = find.byType(MutationButtons);
      await tester.ensureVisible(mutationButtons);
      await tester.pumpAndSettle();
      final editButton = find.descendant(
        of: mutationButtons,
        matching: find.text('EDIT'),
      );
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Failed to update recipe'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(EditRecipeModal),
          matching: find.byKey(const ValueKey('edit-recipe-submit-error')),
        ),
        findsOneWidget,
      );

      ScaffoldMessenger.of(tester.element(find.byType(RecipeDetailsScreen)))
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(recipeCubit.updatedCalls, hasLength(2));
      expect(find.byType(EditRecipeModal), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Failed to update recipe'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(EditRecipeModal),
          matching: find.byKey(const ValueKey('edit-recipe-submit-error')),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'CreateRecipeModal locks close button, barrier tap, and back navigation while saving',
    (tester) async {
      final completer = Completer<bool>();
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipeCubit = _FakeRecipeCubit(submitCompleter: completer);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(recipeCubit, foodCubit, const RecipesScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('recipe-form-name-input')),
        'Slow Recipe',
      );
      final addIngredientBtn = find.byKey(
        const ValueKey('recipe-form-add-item-btn'),
      );
      await tester.ensureVisible(addIngredientBtn);
      await tester.tap(addIngredientBtn);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      final closeBtn = find
          .descendant(
            of: find.byType(AppModal),
            matching: find.byIcon(Icons.close),
          )
          .first;
      await tester.ensureVisible(closeBtn);
      await tester.tap(closeBtn);
      await tester.pump();
      expect(find.byType(CreateRecipeModal), findsOneWidget);

      await Navigator.of(tester.element(find.byType(CreateRecipeModal)))
          .maybePop();
      await tester.pump();
      expect(find.byType(CreateRecipeModal), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(find.byType(CreateRecipeModal), findsOneWidget);

      completer.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(CreateRecipeModal), findsNothing);
    },
  );

  testWidgets(
    'EditRecipeModal locks dismissal while saving and unlocks on failure',
    (tester) async {
      final completer = Completer<bool>();
      final foodCubit = _FakeFoodCubit([_buildFood()]);
      final recipe = _buildRecipe(id: 21, name: 'Slow Oats');
      final recipeCubit = _FakeRecipeCubit(
        submitCompleter: completer,
        initialRecipe: recipe,
      );
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        _buildApp(
          recipeCubit,
          foodCubit,
          const RecipeDetailsScreen(recipeId: 21),
        ),
      );
      await tester.pumpAndSettle();

      final mutationButtons = find.byType(MutationButtons);
      await tester.ensureVisible(mutationButtons);
      await tester.pumpAndSettle();
      final editButton = find.descendant(
        of: mutationButtons,
        matching: find.text('EDIT'),
      );
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('recipe-form-save-btn'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      final closeBtn = find
          .descendant(
            of: find.byType(AppModal),
            matching: find.byIcon(Icons.close),
          )
          .first;
      await tester.ensureVisible(closeBtn);
      await tester.tap(closeBtn);
      await tester.pump();
      expect(find.byType(EditRecipeModal), findsOneWidget);

      await Navigator.of(tester.element(find.byType(EditRecipeModal)))
          .maybePop();
      await tester.pump();
      expect(find.byType(EditRecipeModal), findsOneWidget);

      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(find.byType(EditRecipeModal), findsOneWidget);

      completer.complete(false);
      await tester.pumpAndSettle();
      expect(find.byType(EditRecipeModal), findsOneWidget);

      await tester.ensureVisible(closeBtn);
      await tester.tap(closeBtn);
      await tester.pumpAndSettle();
      expect(find.byType(EditRecipeModal), findsNothing);
    },
  );
}
