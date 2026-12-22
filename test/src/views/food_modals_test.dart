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
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/foods_screen.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/in_memory_editor_draft_cubit.dart';

class _FakeFoodCubit extends FoodCubit {
  final bool shouldFail;
  final Completer<bool>? submitCompleter;
  final List<FoodInput> createdInputs = [];
  final List<(int, FoodInput)> updatedCalls = [];

  _FakeFoodCubit({
    this.shouldFail = false,
    this.submitCompleter,
    FoodDto? initialFood,
  }) : super(foodRepository: FoodRepository.create()) {
    if (initialFood != null) {
      emit(
        state.copyWith(
          foods: [initialFood],
          foodPagination: state.foodPagination.copyWith(total: 1),
          selectedFood: Nullable(initialFood),
        ),
      );
    }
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
  Future<void> getFood(int id) async {}

  @override
  Future<bool> createFood(
    FoodInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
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
              description: 'Failed to create food',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final created = FoodDto(
      id: 99,
      name: input.name,
      category: input.category,
      brand: input.brand.value,
      barcode: input.barcode.value,
      servingSizeBaseGrams: input.servingSizeBaseGrams,
      caloriesBase: input.caloriesBase,
      proteinBase: input.proteinBase,
      carbsBase: input.carbsBase,
      fatBase: input.fatBase,
      fiberBase: input.fiberBase.value,
      sodiumBase: input.sodiumBase.value,
      micros: input.micros.value,
      isFavorite: input.isFavorite,
      createdBy: createdBy,
      portions: [
        for (var i = 0; i < input.portions.length; i++)
          FoodPortionDto(
            id: i + 1,
            foodId: 99,
            portionName: input.portions[i].portionName,
            gramWeight: input.portions[i].gramWeight,
          ),
      ],
    );

    emit(
      state.copyWith(
        foods: [created, ...state.foods],
        selectedFood: Nullable(created),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  @override
  Future<bool> updateFood(int id, FoodInput input, {String? draftScope}) async {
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
              description: 'Failed to update food',
            ),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final existing = state.selectedFood;
    final updated = FoodDto(
      id: id,
      name: input.name,
      category: input.category,
      brand: input.brand.value,
      barcode: input.barcode.value,
      servingSizeBaseGrams: input.servingSizeBaseGrams,
      caloriesBase: input.caloriesBase,
      proteinBase: input.proteinBase,
      carbsBase: input.carbsBase,
      fatBase: input.fatBase,
      fiberBase: input.fiberBase.value,
      sodiumBase: input.sodiumBase.value,
      micros: input.micros.value,
      isFavorite: input.isFavorite,
      createdBy: existing?.createdBy ?? CreatedBy.user,
      portions: [
        for (var i = 0; i < input.portions.length; i++)
          FoodPortionDto(
            id: i + 1,
            foodId: id,
            portionName: input.portions[i].portionName,
            gramWeight: input.portions[i].gramWeight,
          ),
      ],
    );

    emit(
      state.copyWith(
        foods: [for (final f in state.foods) f.id == id ? updated : f],
        selectedFood: Nullable(updated),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }
}

FoodDto _buildFood({
  int id = 1,
  String name = 'Rolled Oats',
  CreatedBy createdBy = CreatedBy.user,
}) {
  return FoodDto(
    id: id,
    name: name,
    category: FoodCategory.grainsAndCereals,
    brand: 'Farm Mill',
    barcode: '0123456789',
    servingSizeBaseGrams: 50,
    caloriesBase: 190,
    proteinBase: 6,
    carbsBase: 32,
    fatBase: 3,
    fiberBase: 5,
    sodiumBase: 10,
    micros: const Micronutrients(potassiumMg: 140),
    isFavorite: true,
    createdBy: createdBy,
    portions: [
      FoodPortionDto(id: 10, foodId: id, portionName: '1 cup', gramWeight: 80),
    ],
  );
}

Widget _buildApp(FoodCubit cubit, Widget home) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<FoodCubit>.value(value: cubit),
      BlocProvider<EditorDraftCubit>(
        create: (_) => createInMemoryEditorDraftCubit(),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(
            path: Routes.foodCreate.name,
            builder: (_, state) => FoodEditScreen.create(
              draftScope: state.uri.queryParameters['draftScope'],
            ),
          ),
          GoRoute(
            path: Routes.foodEdit.name,
            builder: (_, state) => FoodEditScreen.edit(
              foodId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: Routes.foodDetails.name,
            builder: (_, state) => FoodDetailsScreen(
              foodId: int.parse(state.pathParameters['id']!),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'FoodsScreen FAB opens FoodEditScreen, creates food, and closes screen',
    (tester) async {
      final cubit = _FakeFoodCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(_buildApp(cubit, const FoodsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Greek Yogurt',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-calories-input')),
        '120',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-protein-input')),
        '15',
      );

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(cubit.createdInputs.first.name, 'Greek Yogurt');
      expect(cubit.createdInputs.first.caloriesBase, 120);
      expect(cubit.createdInputs.first.proteinBase, 15);
      expect(find.byType(FoodEditScreen), findsNothing);
    },
  );

  testWidgets(
    'Failed food creation keeps FoodEditScreen open and displays error',
    (tester) async {
      final cubit = _FakeFoodCubit(shouldFail: true);
      addTearDown(cubit.close);

      await tester.pumpWidget(_buildApp(cubit, const FoodsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Duplicate Food',
      );

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FoodEditScreen),
          matching: find.text('Failed to create food'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FoodDetailsScreen edit button opens FoodEditScreen, updates food preserving metadata, and closes screen',
    (tester) async {
      final food = _buildFood(id: 7, name: 'Rolled Oats');
      final cubit = _FakeFoodCubit(initialFood: food);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 7)),
      );
      await tester.pumpAndSettle();

      final editButton = find.descendant(
        of: find.byType(AppMutationButtons),
        matching: find.text('EDIT'),
      );
      await tester.scrollUntilVisible(editButton, 200);
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Steel Cut Oats',
      );

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      final (updatedId, input) = cubit.updatedCalls.first;
      expect(updatedId, 7);
      expect(input.name, 'Steel Cut Oats');
      expect(input.barcode.value, '0123456789');
      expect(input.micros.value?.potassiumMg, 140);
      expect(input.isFavorite, isTrue);
      expect(input.portions, hasLength(1));
      expect(find.byType(FoodEditScreen), findsNothing);
      expect(find.textContaining('STEEL CUT OATS'), findsOneWidget);
    },
  );

  testWidgets(
    'Failed food update keeps FoodEditScreen open and displays error',
    (tester) async {
      final food = _buildFood(id: 8, name: 'Almond Butter');
      final cubit = _FakeFoodCubit(shouldFail: true, initialFood: food);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 8)),
      );
      await tester.pumpAndSettle();

      final editButton = find.descendant(
        of: find.byType(AppMutationButtons),
        matching: find.text('EDIT'),
      );
      await tester.scrollUntilVisible(editButton, 200);
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Crunchy Almond Butter',
      );

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FoodEditScreen),
          matching: find.text('Failed to update food'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FoodDetailsScreen hides AppMutationButtons for system-authored food',
    (tester) async {
      final food = _buildFood(
        id: 9,
        name: 'Chicken Breast',
        createdBy: CreatedBy.system,
      );
      final cubit = _FakeFoodCubit(initialFood: food);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 9)),
      );
      await tester.pumpAndSettle();

      final systemCallout = find.text(
        'This is a system-provided food. It cannot be edited or deleted.',
      );
      await tester.scrollUntilVisible(systemCallout, 200);
      expect(find.byType(AppMutationButtons), findsNothing);
      expect(systemCallout, findsOneWidget);
      expect(
        find.byKey(const ValueKey('food-details-micros-section')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FoodEditScreen expands micronutrients section and submits optional nutrients',
    (tester) async {
      final cubit = _FakeFoodCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(_buildApp(cubit, const FoodsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Fortified Milk',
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
      await tester.enterText(calciumField, '300');

      final vitDField = find.byKey(
        const ValueKey('food-form-micro-vitamin_d_iu'),
      );
      await tester.ensureVisible(vitDField);
      await tester.enterText(vitDField, '100');

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(1));
      expect(cubit.createdInputs.first.micros.value?.calciumMg, 300);
      expect(cubit.createdInputs.first.micros.value?.vitaminDIu, 100);
      expect(find.byType(FoodEditScreen), findsNothing);
    },
  );

  testWidgets(
    'FoodDetailsScreen expands micronutrients and FoodEditScreen updates them',
    (tester) async {
      final food = _buildFood(id: 11, name: 'Rolled Oats');
      final cubit = _FakeFoodCubit(initialFood: food);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 11)),
      );
      await tester.pumpAndSettle();

      final detailsMicros = find.byKey(
        const ValueKey('food-details-micros-section'),
      );
      expect(detailsMicros, findsOneWidget);
      await tester.ensureVisible(detailsMicros);
      await tester.tap(detailsMicros);
      await tester.pumpAndSettle();

      expect(find.text('Potassium'), findsOneWidget);
      expect(find.text('140 mg'), findsOneWidget);

      final mutationButtons = find.byType(AppMutationButtons);
      await tester.ensureVisible(mutationButtons);
      await tester.pumpAndSettle();
      final editButton = find.descendant(
        of: mutationButtons,
        matching: find.text('EDIT'),
      );
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      final formMicros = find.byKey(const ValueKey('food-form-micros-section'));
      await tester.ensureVisible(formMicros);
      await tester.tap(formMicros);
      await tester.pumpAndSettle();

      final ironField = find.byKey(const ValueKey('food-form-micro-iron_mg'));
      await tester.ensureVisible(ironField);
      await tester.enterText(ironField, '4');

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(1));
      expect(cubit.updatedCalls.first.$2.micros.value?.potassiumMg, 140);
      expect(cubit.updatedCalls.first.$2.micros.value?.ironMg, 4);
      expect(find.byType(FoodEditScreen), findsNothing);
      expect(find.text('Iron'), findsOneWidget);
      expect(find.text('4 mg'), findsOneWidget);
    },
  );

  testWidgets(
    'Retrying failed food creation keeps FoodEditScreen open with inline error',
    (tester) async {
      final cubit = _FakeFoodCubit(shouldFail: true);
      addTearDown(cubit.close);

      await tester.pumpWidget(_buildApp(cubit, const FoodsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'Duplicate Food',
      );

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Failed to create food'), findsOneWidget);

      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.createdInputs, hasLength(2));
      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Failed to create food'), findsOneWidget);
    },
  );

  testWidgets(
    'Retrying failed food update keeps FoodEditScreen open with inline error',
    (tester) async {
      final food = _buildFood(id: 12, name: 'Almond Butter');
      final cubit = _FakeFoodCubit(shouldFail: true, initialFood: food);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 12)),
      );
      await tester.pumpAndSettle();

      final editButton = find.descendant(
        of: find.byType(AppMutationButtons),
        matching: find.text('EDIT'),
      );
      await tester.scrollUntilVisible(editButton, 200);
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Failed to update food'), findsOneWidget);

      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(cubit.updatedCalls, hasLength(2));
      expect(find.byType(FoodEditScreen), findsOneWidget);
      expect(find.text('Failed to update food'), findsOneWidget);
    },
  );

  testWidgets('FoodEditScreen locks back navigation while saving', (
    tester,
  ) async {
    final completer = Completer<bool>();
    final cubit = _FakeFoodCubit(submitCompleter: completer);
    addTearDown(cubit.close);

    await tester.pumpWidget(_buildApp(cubit, const FoodsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('food-form-name-input')),
      'Slow Food',
    );
    final saveBtn = find.byKey(const ValueKey('draft-form-save'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();

    await Navigator.of(tester.element(find.byType(FoodEditScreen))).maybePop();
    await tester.pump();
    expect(find.byType(FoodEditScreen), findsOneWidget);

    completer.complete(true);
    await tester.pumpAndSettle();
    expect(find.byType(FoodEditScreen), findsNothing);
  });

  testWidgets(
    'Edit FoodEditScreen locks back navigation while saving and unlocks on failure',
    (tester) async {
      final completer = Completer<bool>();
      final cubit = _FakeFoodCubit(
        submitCompleter: completer,
        initialFood: _buildFood(id: 21, name: 'Slow Butter'),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _buildApp(cubit, const FoodDetailsScreen(foodId: 21)),
      );
      await tester.pumpAndSettle();

      final editButton = find.descendant(
        of: find.byType(AppMutationButtons),
        matching: find.text('EDIT'),
      );
      await tester.scrollUntilVisible(editButton, 200);
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const ValueKey('draft-form-save'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();

      await Navigator.of(tester.element(find.byType(FoodEditScreen)))
          .maybePop();
      await tester.pump();
      expect(find.byType(FoodEditScreen), findsOneWidget);

      completer.complete(false);
      await tester.pumpAndSettle();
      expect(find.byType(FoodEditScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(FoodEditScreen), findsNothing);
    },
  );
}
