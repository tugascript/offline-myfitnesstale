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
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipes_screen.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';

class _FakeRecipeCubit extends RecipeCubit {
  int? toggledRecipeId;
  String? lastSearch;
  bool? lastIsFavorite;

  _FakeRecipeCubit(List<RecipeDto> recipes)
    : super(recipeRepository: RecipeRepository.create()) {
    emit(
      state.copyWith(
        recipes: recipes,
        selectedRecipe: recipes.isNotEmpty ? Nullable(recipes.first) : null,
      ),
    );
  }

  @override
  Future<void> getRecipes({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {
    lastSearch = search;
    lastIsFavorite = isFavorite;
  }

  @override
  Future<void> getRecipe(int id) async {
    final found = state.recipes.where((r) => r.id == id).firstOrNull;
    if (found != null) {
      emit(state.copyWith(selectedRecipe: Nullable(found)));
    }
  }

  @override
  Future<bool> toggleFavorite(int id) async {
    toggledRecipeId = id;
    final updated = state.recipes.map((r) {
      if (r.id == id) {
        return r.copyWith(isFavorite: !r.isFavorite);
      }
      return r;
    }).toList();
    final updatedSelected = state.selectedRecipe?.id == id
        ? state.selectedRecipe!.copyWith(
            isFavorite: !state.selectedRecipe!.isFavorite,
          )
        : null;
    emit(
      state.copyWith(
        recipes: updated,
        selectedRecipe: Nullable(updatedSelected),
      ),
    );
    return true;
  }
}

void main() {
  const testRecipe = RecipeDto(
    id: 42,
    name: 'Protein Oatmeal',
    servingsYield: 1,
    servingCalories: 350,
    servingProtein: 25,
    servingCarbs: 45,
    servingFat: 7,
    isFavorite: false,
    createdBy: CreatedBy.user,
  );

  testWidgets(
    'RecipesScreen renders SearchFavoriteForm and allows search with favorite filter',
    (tester) async {
      final cubit = _FakeRecipeCubit([testRecipe]);
      addTearDown(cubit.close);

      final router = GoRouter(
        initialLocation: Routes.recipes.name,
        routes: [
          GoRoute(
            path: Routes.recipes.name,
            builder: (_, _) => const RecipesScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        BlocProvider<RecipeCubit>.value(
          value: cubit,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SearchFavoriteForm), findsOneWidget);
      expect(find.text('Protein Oatmeal'), findsOneWidget);

      // Expand collapsible filters and toggle favorite filter
      await tester.tap(
        find.byKey(const ValueKey('search-favorite-filters-toggle')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FavoriteCheckbox));
      await tester.pumpAndSettle();

      // Submit search
      await tester.tap(find.byType(AppSearchButton));
      await tester.pumpAndSettle();

      expect(cubit.lastIsFavorite, isTrue);
    },
  );

  testWidgets('RecipesScreen omits inline favorite button on list items', (
    tester,
  ) async {
    final cubit = _FakeRecipeCubit([testRecipe]);
    addTearDown(cubit.close);

    final router = GoRouter(
      initialLocation: Routes.recipes.name,
      routes: [
        GoRoute(
          path: Routes.recipes.name,
          builder: (_, _) => const RecipesScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<RecipeCubit>.value(
        value: cubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final itemHeart = find.descendant(
      of: find.byKey(const ValueKey('recipe-item-42')),
      matching: find.byType(FavoriteIconButton),
    );
    expect(itemHeart, findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('recipe-item-42')),
        matching: find.byIcon(Icons.arrow_forward_ios),
      ),
      findsOneWidget,
    );
  });

  testWidgets('RecipeDetailsScreen allows toggling favorite', (tester) async {
    final cubit = _FakeRecipeCubit([testRecipe]);
    addTearDown(cubit.close);

    final router = GoRouter(
      initialLocation: '/recipes/42',
      routes: [
        GoRoute(
          path: Routes.recipeDetails.name,
          builder: (_, _) => const RecipeDetailsScreen(recipeId: 42),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<RecipeCubit>.value(
        value: cubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Servings: 1'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pumpAndSettle();

    expect(cubit.toggledRecipeId, 42);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });
}
