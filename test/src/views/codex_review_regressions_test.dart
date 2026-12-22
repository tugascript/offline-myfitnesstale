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
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_edit_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

FoodDto _food({required int id, required String name}) => FoodDto(
  id: id,
  name: name,
  category: FoodCategory.grainsAndCereals,
  servingSizeBaseGrams: 100,
  caloriesBase: 389,
  proteinBase: 17,
  carbsBase: 66,
  fatBase: 7,
  isFavorite: false,
  createdBy: CreatedBy.user,
  portions: [
    FoodPortionDto(id: id * 10, foodId: id, portionName: 'Cup', gramWeight: 80),
  ],
);

class _FakeFoodCubit extends FoodCubit {
  final List<FoodDto> extraFoods;

  _FakeFoodCubit({List<FoodDto> foods = const [], this.extraFoods = const []})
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

  @override
  Future<List<FoodDto>> getFoodsByIds(List<int> ids) async {
    return [
      for (final food in extraFoods)
        if (ids.contains(food.id)) food,
    ];
  }
}

class _FakeRecipeCubit extends RecipeCubit {
  _FakeRecipeCubit({RecipeDto? selectedRecipe})
    : super(recipeRepository: RecipeRepository.create()) {
    emit(
      state.copyWith(
        recipes: selectedRecipe != null ? [selectedRecipe] : const [],
        selectedRecipe: Nullable(selectedRecipe),
      ),
    );
  }

  @override
  Future<void> getRecipe(int id) async {}
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxTicks = 40,
}) async {
  for (var i = 0; i < maxTicks; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) break;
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
    'RecipeEditScreen settles without rebuild loop when ingredient foods hydrate into _referencedFoods',
    (tester) async {
      final hydratedFood = _food(id: 99, name: 'Hydrated Chia');
      final recipe = RecipeDto(
        id: 12,
        name: 'Chia Pudding',
        servingsYield: 1,
        servingCalories: 300,
        servingProtein: 10,
        servingCarbs: 30,
        servingFat: 12,
        createdBy: CreatedBy.user,
        items: const [
          RecipeItemDto(
            id: 1,
            recipeId: 12,
            foodId: 99,
            portionId: 990,
            amount: 1,
            totalCalories: 300,
            totalProtein: 10,
            totalCarbs: 30,
            totalFat: 12,
          ),
        ],
      );

      final draftCubit = EditorDraftCubit(EditorDraftRepository());
      final foodCubit = _FakeFoodCubit(
        foods: [_food(id: 1, name: 'Oats')],
        extraFoods: [hydratedFood],
      );
      final recipeCubit = _FakeRecipeCubit(selectedRecipe: recipe);
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
            BlocProvider<RecipeCubit>.value(value: recipeCubit),
          ],
          child: const MaterialApp(home: RecipeEditScreen.edit(recipeId: 12)),
        ),
      );

      await _pumpUntilFound(tester, find.text('Chia Pudding'));
      await tester.pumpAndSettle();

      // If _mergeFoods() caused an infinite post-frame loop, pumpAndSettle
      // above would have timed out and the draft would remain dirty/unsaved.
      expect(find.byKey(const ValueKey('draft-form-dirty-cue')), findsNothing);
    },
  );

  testWidgets(
    'FoodEditScreen.create clears persisted creation draft when form returns to pristine',
    (tester) async {
      final draftRepo = EditorDraftRepository();
      final draftCubit = EditorDraftCubit(draftRepo);
      final foodCubit = _FakeFoodCubit();
      addTearDown(draftCubit.close);
      addTearDown(foodCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            BlocProvider<FoodCubit>.value(value: foodCubit),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const FoodEditScreen.create(),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await _pumpUntilFound(
        tester,
        find.byKey(const ValueKey('food-form-name-input')),
      );

      final nameField = find.byKey(const ValueKey('food-form-name-input'));
      await tester.enterText(nameField, 'Temp Oats');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _flushRealAsync(tester);
      await tester.pump();

      final savedBefore = await tester.runAsync(
        () => draftRepo.listUnpublishedDrafts(['food']),
      );
      expect(savedBefore?.value, hasLength(1));

      // Erase back to pristine initial value -> persisted draft must be cleared.
      await tester.enterText(nameField, '');
      await tester.pump();
      await _flushRealAsync(tester);
      await tester.pump();

      final savedAfter = await tester.runAsync(
        () => draftRepo.listUnpublishedDrafts(['food']),
      );
      expect(savedAfter?.value, isEmpty);

      // Back exits cleanly without prompting "Unsaved changes".
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Unsaved changes'), findsNothing);
      expect(find.byType(FoodEditScreen), findsNothing);
    },
  );

  testWidgets(
    'DraftFormScaffold keeps editor open when Keep draft and leave flush fails',
    (tester) async {
      final db = await tester.runAsync(() => DatabaseHelper().db);
      await tester.runAsync(
        () => db!.execute('''
          CREATE TRIGGER fail_draft_writes
          BEFORE INSERT ON ${EditorDraft.table}
          BEGIN
            SELECT RAISE(ABORT, 'simulated disk full');
          END;
        '''),
      );
      addTearDown(() async {
        await tester.runAsync(
          () => db!.execute('DROP TRIGGER IF EXISTS fail_draft_writes'),
        );
      });

      final draftCubit = EditorDraftCubit(EditorDraftRepository());
      addTearDown(draftCubit.close);

      var dirty = false;
      var version = 0;

      await tester.pumpWidget(
        BlocProvider<EditorDraftCubit>.value(
          value: draftCubit,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StatefulBuilder(
                          builder: (context, setState) => DraftFormScaffold(
                            title: 'Test Editor',
                            scope: 'food:new:fail-test',
                            isNew: true,
                            baseFingerprint: '{}',
                            formVersion: version,
                            isBusy: false,
                            isDirty: dirty,
                            encodeDraft: () => '{"v":1,"base":"{}","items":{"details":{"name":"X"},"form":{}}}',
                            onRestoreDraft: (_) => true,
                            onSave: () async => false,
                            child: TextButton(
                              onPressed: () => setState(() {
                                dirty = true;
                                version++;
                              }),
                              child: const Text('Make Dirty'),
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Open Editor'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Editor'));
      await _pumpUntilFound(tester, find.text('Make Dirty'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make Dirty'));
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('KEEP DRAFT AND LEAVE'), findsOneWidget);

      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await _pumpUntilFound(tester, find.text('Could not save draft locally'));

      // Editor must stay open with write failure cue because flush failed.
      expect(find.byType(DraftFormScaffold), findsOneWidget);
      expect(find.text('Could not save draft locally'), findsOneWidget);
    },
  );
}
