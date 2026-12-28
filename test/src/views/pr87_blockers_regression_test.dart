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
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/common/editors/editor_draft_session.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_edit_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_draft_codec.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_form.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/create_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/edit_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_form_widget.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_search_form.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goal_edit_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_draft_codec.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/macro_goal_form.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_edit_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_draft_codec.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_form_widget.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import 'package:sqflite/sqflite.dart';

import '../../support/in_memory_editor_draft_cubit.dart';
import '../../support/test_database.dart';

Uint8List _testJpgBytes() {
  final image = img.Image(width: 80, height: 60);
  img.fill(image, color: img.ColorRgb8(10, 120, 200));
  return Uint8List.fromList(img.encodeJpg(image));
}

Widget _wrapApp(Widget child) => MaterialApp(home: child);

final class _StubExerciseCubit extends ExerciseCubit {
  final ExerciseDto? refreshedExercise;
  final Completer<bool>? deleteCompleter;
  final bool shouldFailCreate;
  final bool failEquipmentSelection;
  int createCalls = 0;

  _StubExerciseCubit({
    ExerciseDto? initialSelected,
    this.refreshedExercise,
    this.deleteCompleter,
    this.shouldFailCreate = false,
    this.failEquipmentSelection = false,
    Map<int, String> equipmentSelection = const {},
    EquipmentDto? initialEquipment,
  }) : super(exerciseRepository: ExerciseRepository.create()) {
    emit(
      state.copyWith(
        selectedExercise: Nullable(initialSelected),
        equipmentSelection: equipmentSelection,
        selectedEquipment: initialEquipment != null
            ? Nullable(
                SelectedEquipment(
                  equipment: initialEquipment,
                  relatedExercises: const [],
                ),
              )
            : const Nullable(null),
      ),
    );
  }

  @override
  Future<void> getExercise(int id) async {
    final next = refreshedExercise;
    if (next != null) {
      emit(state.copyWith(selectedExercise: Nullable(next), isLoading: false));
    }
  }

  @override
  Future<void> getEquipment(int id) async {}

  @override
  Future<bool> getSelectionEquipments() async {
    if (failEquipmentSelection) {
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to get equipments',
            ),
          ),
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Future<bool> createEquipment(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    createCalls++;
    if (shouldFailCreate) {
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(type: 'invalidInput', description: 'Duplicate name'),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> updateEquipment(int id, EquipmentInput input) async {
    emit(state.copyWith(isLoading: false, error: const Nullable(null)));
    return true;
  }

  @override
  Future<bool> deleteEquipment(int id) async {
    final completer = deleteCompleter;
    if (completer != null) {
      emit(state.copyWith(isLoading: true));
      final ok = await completer.future;
      emit(
        state.copyWith(
          isLoading: false,
          selectedEquipment: ok ? const Nullable(null) : null,
        ),
      );
      return ok;
    }
    return true;
  }
}

final class _CountingInMemoryEditorDraftDao extends InMemoryEditorDraftDao {
  int writeCalls = 0;
  int deleteCalls = 0;

  @override
  Future<void> delete(String scope, [Transaction? trx]) async {
    deleteCalls++;
    await super.delete(scope, trx);
  }

  @override
  Future<void> write(String scope, String payload, [Transaction? trx]) async {
    writeCalls++;
    await super.write(scope, payload, trx);
  }
}

final class _StubMacroCubit extends MacroTrackingCubit {
  int createCalls = 0;

  _StubMacroCubit()
    : super(macroTrackingRepository: MacroTrackingRepository.create());

  @override
  Future<MacroGoalSaveStatus> createMacroGoal(
    WeekMacroGoalInput input, {
    String? draftScope,
  }) async {
    createCalls++;
    if (draftScope != null && draftScope.isNotEmpty) {
      try {
        await EditorDraftDao().delete(draftScope);
      } catch (_) {
        emit(
          state.copyWith(
            error: const Nullable(
              ErrorState(
                type: 'operationFailure',
                description: 'Failed to create macro goal',
              ),
            ),
          ),
        );
        return MacroGoalSaveStatus.failed;
      }
    }
    emit(
      state.copyWith(
        error: const Nullable(
          ErrorState(type: 'operationFailure', description: 'Refresh failed'),
        ),
      ),
    );
    return MacroGoalSaveStatus.savedRefreshFailed;
  }

  @override
  Future<MacroGoalDto?> getMacroGoal(int id) async => null;
}

final class _StubFoodCubit extends FoodCubit {
  final Completer<List<FoodDto>>? hydrationCompleter;
  final List<FoodDto> hydratedFoods;
  final FoodDto? refreshedFood;
  final List<List<int>> requestedIds = [];

  _StubFoodCubit({
    List<FoodDto> foods = const [],
    this.hydrationCompleter,
    this.hydratedFoods = const [],
    this.refreshedFood,
  }) : super(foodRepository: FoodRepository.create()) {
    emit(state.copyWith(foods: foods));
  }

  @override
  Future<void> getFood(int id) async {
    final next = refreshedFood;
    if (next != null) {
      emit(state.copyWith(selectedFood: Nullable(next), isLoading: false));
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
  Future<List<FoodDto>> getUnfilteredFoods({int limit = 100}) async =>
      state.foods;

  @override
  Future<List<FoodDto>> getFoodsByIds(List<int> ids) async {
    requestedIds.add(ids);
    if (hydrationCompleter != null) {
      return hydrationCompleter!.future;
    }
    return hydratedFoods.where((f) => ids.contains(f.id)).toList();
  }
}

final class _StubRecipeCubit extends RecipeCubit {
  final List<RecipeInput> createdInputs = [];
  final RecipeDto? refreshedRecipe;

  _StubRecipeCubit({this.refreshedRecipe})
    : super(recipeRepository: RecipeRepository.create());

  @override
  Future<void> getRecipe(int id) async {
    final next = refreshedRecipe;
    if (next != null) {
      emit(state.copyWith(selectedRecipe: Nullable(next), isLoading: false));
    }
  }

  @override
  Future<bool> createRecipe(
    RecipeInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    createdInputs.add(input);
    return true;
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxPumps = 40,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  group('Blocker #1: Equipment modal deadlock & photo save errors', () {
    testWidgets(
      'CreateEquipmentModal unlocks after cancelled photo pick and failed submit',
      (tester) async {
        final cubit = _StubExerciseCubit(shouldFailCreate: true);
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: CreateEquipmentModal(
                  pickImageBytes: (_) async => null,
                  editPictureBytes: (bytes) async => bytes,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Upload'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gallery'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('None'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, 'Rack');
        await tester.pump();
        await tester.tap(find.text('CREATE EQUIPMENT'));
        await tester.pumpAndSettle();

        expect(cubit.createCalls, 1);
        expect(find.text('Duplicate name'), findsOneWidget);
        final submitButton = tester.widget<AppElevatedButton>(
          find.widgetWithText(AppElevatedButton, 'CREATE EQUIPMENT'),
        );
        expect(submitButton.isLoading, isFalse);
      },
    );

    testWidgets(
      'EditEquipmentModal catches savePictureBytes exceptions and unlocks',
      (tester) async {
        final cubit = _StubExerciseCubit();
        addTearDown(cubit.close);
        final brokenStorage = LocalFileStorageService(
          directoryProvider: () async =>
              throw const FileSystemException('disk full'),
        );
        const equipment = EquipmentDto(
          id: 7,
          name: 'Barbell',
          rarity: EquipmentRarity.common,
          createdBy: CreatedBy.user,
        );

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: EditEquipmentModal(
                  equipment: equipment,
                  storageService: brokenStorage,
                  pickImageBytes: (_) async => _testJpgBytes(),
                  editPictureBytes: (bytes) async => bytes,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Upload'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Gallery'));
        await tester.pumpAndSettle();
        final updateBtn = find.text('UPDATE EQUIPMENT');
        await tester.ensureVisible(updateBtn);
        await tester.tap(updateBtn);
        await tester.pumpAndSettle();

        expect(find.text('Failed to save equipment photo'), findsOneWidget);
        final submitButton = tester.widget<AppElevatedButton>(
          find.widgetWithText(AppElevatedButton, 'UPDATE EQUIPMENT'),
        );
        expect(submitButton.isLoading, isFalse);
      },
    );
  });

  group('Blocker #2: MacroGoal draft codec & pristine detection', () {
    test('MacroGoalDayGroupDraftSnapshot preserves metadata and canonical day order', () {
      const goal = MacroGoalDto(
        id: 1,
        name: 'Cycling Plan',
        goalType: MacroGoalType.calorieCycling,
        phase: WeightGoalPhase.cut,
        targetCalories: 2200,
        targetProtein: 180,
        targetCarbs: 220,
        targetFat: 60,
        isActive: true,
        days: [
          DayMacroGoalDto(
            id: 10,
            weekMacroGoalId: 1,
            name: 'High Carb Training',
            days: [DayOfWeek.friday, DayOfWeek.monday, DayOfWeek.monday],
            targetCalories: 2500,
            targetProtein: 180,
            targetCarbs: 310,
            targetFat: 60,
            targetFiber: 38,
            targetSodium: 2400,
            phase: WeightGoalPhase.bulk,
          ),
        ],
      );

      final snapshot = MacroGoalDraftSnapshot.fromGoal(goal);
      final restored = MacroGoalDraftSnapshot.fromJson(
        jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>,
      );
      expect(restored, isNotNull);
      expect(restored, equals(snapshot));
      final group = restored!.dayGroups.single;
      expect(group.days, [DayOfWeek.monday, DayOfWeek.friday]);
      expect(group.preservedName, 'High Carb Training');
      expect(group.preservedFiber, 38);
      expect(group.preservedSodium, 2400);
      expect(group.preservedPhase, WeightGoalPhase.bulk);
    });

    testWidgets(
      'MacroGoalForm initial snapshot matches empty() and toggling Cycling -> Flat stays pristine',
      (tester) async {
        final formKey = GlobalKey<MacroGoalFormState>();
        MacroGoalDraftSnapshot? latest;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: SingleChildScrollView(
                child: MacroGoalForm(
                  key: formKey,
                  onSnapshotChanged: (snapshot) => latest = snapshot,
                  onSubmit: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final empty = MacroGoalDraftSnapshot.empty();
        expect(empty.calories, '1985');
        expect(formKey.currentState!.buildSnapshot(), equals(empty));

        await tester.tap(find.text('Calorie Cycling'));
        await tester.pumpAndSettle();
        expect(latest!.dayGroups, isNotEmpty);

        await tester.tap(find.text('Flat Week'));
        await tester.pumpAndSettle();
        expect(latest!.dayGroups, isEmpty);
        expect(latest, equals(empty));
      },
    );
  });

  group('Blocker #3: Collapsible filter Clear does not re-apply dropdown', () {
    testWidgets(
      'FoodSearchForm Clear submits null category while filters stay expanded',
      (tester) async {
        FoodCategory? submittedCategory = FoodCategory.dairyAndEggs;
        var submitCount = 0;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: FoodSearchForm(
                isLoading: false,
                initialName: '',
                initialIsFavorite: false,
                initialCategory: FoodCategory.meatAndPoultry,
                onSubmit: ({required name, category, required isFavorite}) {
                  submitCount++;
                  submittedCategory = category;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Clear'), findsOneWidget);
        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();

        expect(submitCount, 1);
        expect(submittedCategory, isNull);
      },
    );

    testWidgets(
      'CommonEntitySearchForm Clear submits null difficulty while expanded',
      (tester) async {
        Difficulty? submittedDifficulty = Difficulty.advanced;
        var submitCount = 0;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: CommonEntitySearchForm(
                nameLabel: 'exercises',
                isLoading: false,
                initialName: '',
                initialIsFavorite: false,
                initialDifficulty: Difficulty.beginner,
                collapsibleFilters: true,
                onSubmit:
                    ({
                      required name,
                      required isFavourite,
                      createdBy,
                      difficulty,
                      muscleGroup,
                      equipmentId,
                    }) {
                      submitCount++;
                      submittedDifficulty = difficulty;
                    },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Clear'));
        await tester.pumpAndSettle();

        expect(submitCount, 1);
        expect(submittedDifficulty, isNull);
      },
    );
  });

  group('Blocker #4: Deleted equipmentId in Exercise draft', () {
    testWidgets(
      'ExerciseForm renders safely and prunes deleted equipmentIds on submit',
      (tester) async {
        final cubit = _StubExerciseCubit(
          equipmentSelection: const {2: 'Dumbbell'},
        );
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();
        Set<int>? submittedEquipmentIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    key: formKey,
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Bench Press',
                    initialMuscleGroup: MuscleGroup.push,
                    initialPrimaryMuscles: const {Muscle.chest},
                    initialDescription: null,
                    initialEquipmentIds: const {},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit:
                        ({
                          required name,
                          required description,
                          required videoUrl,
                          picture,
                          uploadedPictureBytes,
                          required details,
                          required equipmentIds,
                          required difficulty,
                          required isFavorite,
                        }) {
                          submittedEquipmentIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        formKey.currentState!.applySnapshot(
          ExerciseDraftSnapshot.empty()
              .copyWithName('Bench Press')
              .copyWithMuscleGroup(MuscleGroup.push, const {Muscle.chest})
              .copyWithEquipmentIds(const {2, 999}),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(formKey.currentState!.submit(), isTrue);
        expect(submittedEquipmentIds, equals({2}));
      },
    );

    testWidgets(
      'ExerciseForm prunes deleted equipmentIds when equipmentSelection is empty',
      (tester) async {
        final cubit = _StubExerciseCubit(equipmentSelection: const {});
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();
        Set<int>? submittedEquipmentIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    key: formKey,
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Push Up',
                    initialMuscleGroup: MuscleGroup.push,
                    initialPrimaryMuscles: const {Muscle.chest},
                    initialDescription: null,
                    initialEquipmentIds: const {},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit:
                        ({
                          required name,
                          required description,
                          required videoUrl,
                          picture,
                          uploadedPictureBytes,
                          required details,
                          required equipmentIds,
                          required difficulty,
                          required isFavorite,
                        }) {
                          submittedEquipmentIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        formKey.currentState!.applySnapshot(
          ExerciseDraftSnapshot.empty()
              .copyWithName('Push Up')
              .copyWithMuscleGroup(MuscleGroup.push, const {Muscle.chest})
              .copyWithEquipmentIds(const {999}),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(formKey.currentState!.submit(), isTrue);
        expect(submittedEquipmentIds, isEmpty);
      },
    );

    testWidgets(
      'ExerciseForm preserves equipmentIds when getSelectionEquipments fails',
      (tester) async {
        final cubit = _StubExerciseCubit(
          equipmentSelection: const {},
          failEquipmentSelection: true,
        );
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();
        Set<int>? submittedEquipmentIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    key: formKey,
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Barbell Row',
                    initialMuscleGroup: MuscleGroup.pull,
                    initialPrimaryMuscles: const {Muscle.lats},
                    initialDescription: null,
                    initialEquipmentIds: const {999},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit:
                        ({
                          required name,
                          required description,
                          required videoUrl,
                          picture,
                          uploadedPictureBytes,
                          required details,
                          required equipmentIds,
                          required difficulty,
                          required isFavorite,
                        }) {
                          submittedEquipmentIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(formKey.currentState!.submit(), isTrue);
        expect(submittedEquipmentIds, equals({999}));
      },
    );
  });

  group('Blocker #5: Draft lifecycle, scope validation & MacroGoal save', () {
    test(
      'resolveNewDraftScope rejects edit, foreign-kind, and empty scopes',
      () {
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'food:new:abc'),
          'food:new:abc',
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'food:edit:42'),
          startsWith('food:new:'),
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: 'recipe:new:abc'),
          startsWith('food:new:'),
        );
        expect(
          resolveNewDraftScope(kind: 'food', requestedScope: '   '),
          startsWith('food:new:'),
        );
        final barePrefixResolved = resolveNewDraftScope(
          kind: 'food',
          requestedScope: 'food:new:',
        );
        expect(barePrefixResolved, startsWith('food:new:'));
        expect(barePrefixResolved, isNot('food:new:'));
        expect(barePrefixResolved.substring('food:new:'.length), isNotEmpty);
      },
    );

    testWidgets(
      'EditorDraftSession does not resurrect a draft on dispose after failed write + cancelPending',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        late EditorDraftSession session;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              Builder(
                builder: (context) {
                  session = EditorDraftSession(
                    scope: 'food:new:resurrect-test',
                    context: context,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        var attempts = 0;
        session.scheduleLazy(() {
          attempts++;
          if (attempts == 1) {
            throw StateError('transient encode error');
          }
          return '{"resurrected":true}';
        });

        final originalOnError = FlutterError.onError;
        final reported = <FlutterErrorDetails>[];
        FlutterError.onError = reported.add;
        bool failed;
        try {
          failed = await session.flushPending();
        } finally {
          FlutterError.onError = originalOnError;
        }
        expect(failed, isFalse);
        expect(reported, hasLength(1));
        expect(session.hasWriteFailure, isTrue);

        session.cancelPending();
        expect(session.hasWriteFailure, isFalse);

        await tester.runAsync(session.dispose);
        expect(attempts, 1);

        final stored = await tester.runAsync(
          () => draftRepo.read('food:new:resurrect-test'),
        );
        expect(stored?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold deletes corrupted draft payload when onRestoreDraft returns false',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:corrupt';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Bad'},
                'form': {'type': 'invalid'},
              },
            }),
          ),
        );

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                title: 'Create Food',
                scope: scope,
                isNew: true,
                baseFingerprint: 'b',
                isDirty: false,
                isBusy: false,
                formVersion: 0,
                encodeDraft: () => null,
                onRestoreDraft: (_) => false,
                onSave: () async => false,
                child: const Text('Body'),
              ),
            ),
          ),
        );
        await tester.pump();
        await _pumpUntilFound(tester, find.text('Body'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );

    testWidgets(
      'MacroGoalEditScreen deletes draft before swapping to savedRefreshFailed screen',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        final macroCubit = _StubMacroCubit();
        addTearDown(macroCubit.close);
        const scope = 'macro_goal:new:refresh-fail';
        final empty = MacroGoalDraftSnapshot.empty();
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            empty.encodeDraftEnvelope(base: empty.baseFingerprint()),
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await tester.pump();
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        final saveButton = find.byKey(const ValueKey('draft-form-save'));
        await tester.tap(saveButton);
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('macro-goal-reload-button')),
        );

        expect(
          find.byKey(const ValueKey('macro-goal-reload-button')),
          findsOneWidget,
        );
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );
    testWidgets(
      'MacroGoalEditScreen.edit shows Macro goal not found instead of unrelated stale state.error',
      (tester) async {
        final macroCubit = _StubMacroCubit();
        addTearDown(macroCubit.close);
        macroCubit.emit(
          macroCubit.state.copyWith(
            error: const Nullable(
              ErrorState(
                type: 'operationFailure',
                description: 'Unrelated water error',
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          BlocProvider<MacroTrackingCubit>.value(
            value: macroCubit,
            child: _wrapApp(const MacroGoalEditScreen.edit(goalId: 999)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Macro goal not found'), findsOneWidget);
        expect(find.text('Unrelated water error'), findsNothing);
      },
    );

    testWidgets(
      'DraftFormScaffold blocks edit, Save, and dirty-leave on failed draft read until Retry Draft Load succeeds',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:read-fail';
        final originalEnvelope = jsonEncode({
          'v': 1,
          'base': 'b',
          'items': {
            'details': {'name': 'Saved Original'},
            'form': {'name': 'Saved Original'},
          },
        });
        await tester.runAsync(() => draftRepo.write(scope, originalEnvelope));

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute(
            'ALTER TABLE ${EditorDraft.table} RENAME TO ${EditorDraft.table}_bak',
          ),
        );
        addTearDown(() async {
          await tester.runAsync(() async {
            final rows = await db!.rawQuery(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='${EditorDraft.table}_bak'",
            );
            if (rows.isNotEmpty) {
              await db.execute(
                'ALTER TABLE ${EditorDraft.table}_bak RENAME TO ${EditorDraft.table}',
              );
            }
          });
        });

        var dirty = false;
        var version = 0;
        var saveCalls = 0;
        Map<String, dynamic>? restoredJson;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    TextButton(
                      key: const ValueKey('external-make-dirty'),
                      onPressed: () => setState(() {
                        dirty = true;
                        version++;
                      }),
                      child: const Text('External Make Dirty'),
                    ),
                    Expanded(
                      child: DraftFormScaffold(
                        title: 'Create Food',
                        scope: scope,
                        isNew: true,
                        baseFingerprint: 'b',
                        isDirty: dirty,
                        isBusy: false,
                        formVersion: version,
                        encodeDraft: () => jsonEncode({
                          'v': 1,
                          'base': 'b',
                          'items': {
                            'details': {'name': 'Overwrite Attempt'},
                            'form': {'name': 'Overwrite Attempt'},
                          },
                        }),
                        onRestoreDraft: (json) {
                          restoredJson = json;
                          return true;
                        },
                        onSave: () async {
                          saveCalls++;
                          return true;
                        },
                        child: const Text('Editable Form Body'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-read')),
        );
        expect(
          find.byKey(const ValueKey('draft-form-draft-error')),
          findsOneWidget,
        );
        expect(find.text('Editable Form Body'), findsNothing);

        // External dirty bump must not trigger autosave or enable Save.
        await tester.tap(find.byKey(const ValueKey('external-make-dirty')));
        await tester.pump(const Duration(milliseconds: 500));

        // Restore table WITHOUT pressing Retry Draft Load: Save must stay blocked.
        await tester.runAsync(
          () => db!.execute(
            'ALTER TABLE ${EditorDraft.table}_bak RENAME TO ${EditorDraft.table}',
          ),
        );
        await tester.tap(
          find.byKey(const ValueKey('draft-form-save')),
          warnIfMissed: false,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(saveCalls, 0);

        final stored = await tester.runAsync(() => draftRepo.read(scope));
        expect(stored?.value, originalEnvelope);

        await tester.tap(find.byKey(const ValueKey('draft-form-retry-read')));
        await _pumpUntilFound(tester, find.text('Draft restored'));
        expect(restoredJson?['name'], 'Saved Original');
        expect(find.text('Editable Form Body'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(saveCalls, 1);
      },
    );

    testWidgets(
      'DraftFormScaffold allows dirty-back during failed draft read without overwriting stored draft',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:read-fail-back';
        final originalEnvelope = jsonEncode({
          'v': 1,
          'base': 'b',
          'items': {
            'details': {'name': 'Keep Original'},
            'form': {'name': 'Keep Original'},
          },
        });
        await tester.runAsync(() => draftRepo.write(scope, originalEnvelope));

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute(
            'ALTER TABLE ${EditorDraft.table} RENAME TO ${EditorDraft.table}_bak',
          ),
        );
        addTearDown(() async {
          await tester.runAsync(() async {
            final rows = await db!.rawQuery(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='${EditorDraft.table}_bak'",
            );
            if (rows.isNotEmpty) {
              await db.execute(
                'ALTER TABLE ${EditorDraft.table}_bak RENAME TO ${EditorDraft.table}',
              );
            }
          });
        });

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DraftFormScaffold(
                          title: 'Create Food',
                          scope: scope,
                          isNew: true,
                          baseFingerprint: 'b',
                          isDirty: true,
                          isBusy: false,
                          formVersion: 1,
                          encodeDraft: () => jsonEncode({
                            'v': 1,
                            'base': 'b',
                            'items': {
                              'details': {'name': 'Overwrite Attempt'},
                              'form': {'name': 'Overwrite Attempt'},
                            },
                          }),
                          onRestoreDraft: (_) => true,
                          onSave: () async => true,
                          child: const Text('Editable Form Body'),
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-read')),
        );
        await tester.runAsync(
          () => db!.execute(
            'ALTER TABLE ${EditorDraft.table}_bak RENAME TO ${EditorDraft.table}',
          ),
        );

        // Back leaves immediately without prompting Keep/Discard or mutating draft.
        await tester.tap(find.byTooltip('Back'));
        await _pumpUntilFound(tester, find.text('Open'));
        expect(find.text('Keep draft and leave'), findsNothing);

        final stored = await tester.runAsync(() => draftRepo.read(scope));
        expect(stored?.value, originalEnvelope);
      },
    );

    testWidgets(
      'DraftFormScaffold blocks edit and Save on failed reentry discard and unlocks after retry',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:edit:123';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Existing Edit Draft'},
                'form': {'name': 'Existing Edit Draft'},
              },
            }),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_reentry
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () => db!.execute(
              'DROP TRIGGER IF EXISTS fail_draft_deletes_reentry',
            ),
          );
        });

        var saveCalls = 0;
        var clearedCalls = 0;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                title: 'Edit Food',
                scope: scope,
                isNew: false,
                baseFingerprint: 'b',
                isDirty: false,
                isBusy: false,
                formVersion: 0,
                encodeDraft: () => null,
                onRestoreDraft: (_) => true,
                onSave: () async {
                  saveCalls++;
                  return true;
                },
                onDraftCleared: () => clearedCalls++,
                child: const Text('Editable Form Body'),
              ),
            ),
          ),
        );

        await _pumpUntilFound(tester, find.text('DISCARD'));
        await tester.tap(find.text('DISCARD'));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-discard')),
        );
        expect(find.text('Editable Form Body'), findsNothing);
        expect(clearedCalls, 0);

        // Save must be blocked while reentry discard is unresolved.
        await tester.tap(
          find.byKey(const ValueKey('draft-form-save')),
          warnIfMissed: false,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(saveCalls, 0);
        final stillThere = await tester.runAsync(() => draftRepo.read(scope));
        expect(stillThere?.value, isNotNull);

        await tester.runAsync(
          () =>
              db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_reentry'),
        );
        await tester.tap(
          find.byKey(const ValueKey('draft-form-retry-discard')),
        );
        await _pumpUntilFound(tester, find.text('Editable Form Body'));
        expect(clearedCalls, 1);

        final deleted = await tester.runAsync(() => draftRepo.read(scope));
        expect(deleted?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold keeps editor open on failed discard and deletes on retry',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:discard-fail';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Draft Item'},
                'form': {'name': 'Draft Item'},
              },
            }),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_discard
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () => db!.execute(
              'DROP TRIGGER IF EXISTS fail_draft_deletes_discard',
            ),
          );
        });

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DraftFormScaffold(
                          title: 'Create Food',
                          scope: scope,
                          isNew: true,
                          baseFingerprint: 'b',
                          isDirty: true,
                          isBusy: false,
                          formVersion: 1,
                          encodeDraft: () => null,
                          onRestoreDraft: (_) => true,
                          onSave: () async => false,
                          child: const Text('Editor Body'),
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await _pumpUntilFound(tester, find.text('Editor Body'));
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DISCARD'));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-draft-error')),
        );

        expect(find.byType(DraftFormScaffold), findsOneWidget);
        final stillThere = await tester.runAsync(() => draftRepo.read(scope));
        expect(stillThere?.value, isNotNull);

        await tester.runAsync(
          () =>
              db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_discard'),
        );
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DISCARD'));
        await _pumpUntilFound(tester, find.text('Open'));

        final deleted = await tester.runAsync(() => draftRepo.read(scope));
        expect(deleted?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold enters cleanup-pending on failed post-save delete and never calls onSave twice',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:cleanup-fail';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Publish Once'},
                'form': {'name': 'Publish Once'},
              },
            }),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_save
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () => db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_save'),
          );
        });

        var saveCalls = 0;
        var clearedCalls = 0;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                title: 'Create Food',
                scope: scope,
                isNew: true,
                baseFingerprint: 'b',
                isDirty: true,
                isBusy: false,
                formVersion: 1,
                encodeDraft: () => null,
                onRestoreDraft: (_) => true,
                onSave: () async {
                  saveCalls++;
                  return true;
                },
                onDraftCleared: () => clearedCalls++,
                child: const Text('Editable Form'),
              ),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.text('Editable Form'));

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-cleanup')),
        );
        expect(saveCalls, 1);
        expect(clearedCalls, 0);
        expect(find.text('Editable Form'), findsNothing);

        // Retrying while DELETE still fails must NOT invoke onSave again.
        final retryButton = find.byKey(
          const ValueKey('draft-form-retry-cleanup'),
        );
        await tester.tap(retryButton);
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          if (retryButton.evaluate().isNotEmpty &&
              !tester.widget<AppElevatedButton>(retryButton).isLoading) {
            break;
          }
        }
        expect(saveCalls, 1);
        expect(clearedCalls, 0);

        // After DELETE succeeds, retry finishes cleanup cleanly.
        await tester.runAsync(
          () => db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_save'),
        );
        await tester.tap(retryButton);
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-cleanup')),
        );
        for (var i = 0; i < 40 && clearedCalls == 0; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }

        expect(saveCalls, 1);
        expect(clearedCalls, 1);
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold persists published tombstone across unmount/remount so onSave never runs twice',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:cleanup-remount';
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            jsonEncode({
              'v': 1,
              'base': 'b',
              'items': {
                'details': {'name': 'Publish Once'},
                'form': {'name': 'Publish Once'},
              },
            }),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_remount
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () => db!.execute(
              'DROP TRIGGER IF EXISTS fail_draft_deletes_remount',
            ),
          );
        });

        var saveCalls = 0;
        var clearedCalls = 0;

        Widget buildEditor() => BlocProvider<EditorDraftCubit>.value(
          value: draftCubit,
          child: _wrapApp(
            DraftFormScaffold(
              key: UniqueKey(),
              title: 'Create Food',
              scope: scope,
              isNew: true,
              baseFingerprint: 'b',
              isDirty: true,
              isBusy: false,
              formVersion: 1,
              encodeDraft: () => null,
              onRestoreDraft: (_) => true,
              onSave: () async {
                saveCalls++;
                return true;
              },
              onDraftCleared: () => clearedCalls++,
              child: const Text('Editable Form'),
            ),
          ),
        );

        await tester.pumpWidget(buildEditor());
        await _pumpUntilFound(tester, find.text('Editable Form'));
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-cleanup')),
        );
        expect(saveCalls, 1);
        expect(clearedCalls, 0);

        // Tombstone is hidden from unpublished drafts list.
        final listed = await tester.runAsync(
          () => draftRepo.listUnpublishedDrafts(const ['food']),
        );
        expect(listed?.value.where((e) => e.scope == scope), isEmpty);

        // Unmount editor completely, drop delete failure, and mount a fresh editor.
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.runAsync(
          () =>
              db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_remount'),
        );

        await tester.pumpWidget(buildEditor());
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('draft-form-retry-cleanup')),
        );
        expect(find.text('Editable Form'), findsNothing);
        expect(find.byKey(const ValueKey('draft-form-save')), findsNothing);
        expect(saveCalls, 1);

        await tester.tap(
          find.byKey(const ValueKey('draft-form-retry-cleanup')),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(saveCalls, 1);
        expect(clearedCalls, 1);
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );

    testWidgets(
      'MacroGoalEditScreen atomically rolls back goal creation on draft delete failure and publishes once after restart',
      (tester) async {
        const scope = 'macro_goal:new:atomic-publish';
        final draftRepo = EditorDraftRepository();
        var draftCubit = EditorDraftCubit(draftRepo);
        var macroCubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        addTearDown(() async {
          await draftCubit.close();
          await macroCubit.close();
        });

        final empty = MacroGoalDraftSnapshot.empty();
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            empty.encodeDraftEnvelope(base: empty.baseFingerprint()),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_atomic_macro
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () => db!.execute(
              'DROP TRIGGER IF EXISTS fail_draft_deletes_atomic_macro',
            ),
          );
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();

        final goalsAfterRollback = await tester.runAsync(
          () => db!.query(WeekMacroGoal.table),
        );
        expect(goalsAfterRollback, isEmpty);
        final draftStillPresent = await tester.runAsync(
          () => draftRepo.read(scope),
        );
        expect(draftStillPresent?.value, isNotNull);

        // Unmount and recreate Cubits to simulate process restart.
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.runAsync(() async {
          await draftCubit.close();
          await macroCubit.close();
          await db!.execute(
            'DROP TRIGGER IF EXISTS fail_draft_deletes_atomic_macro',
          );
        });

        draftCubit = EditorDraftCubit(draftRepo);
        macroCubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        final initialRevision = draftCubit.revision.value.seq;

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();

        final goalsAfterCommit = await tester.runAsync(
          () => db!.query(WeekMacroGoal.table),
        );
        expect(goalsAfterCommit, hasLength(1));
        final draftAfterCommit = await tester.runAsync(
          () => draftRepo.read(scope),
        );
        expect(draftAfterCommit?.value, isNull);
        expect(draftCubit.revision.value.seq, greaterThan(initialRevision));
      },
    );

    testWidgets(
      'MacroGoalEditScreen savedRefreshFailed requires atomic draft delete and bumps revision without post-commit delete',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        final macroCubit = _StubMacroCubit();
        addTearDown(macroCubit.close);
        const scope = 'macro_goal:new:refresh-cleanup-fail';
        final empty = MacroGoalDraftSnapshot.empty();
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            empty.encodeDraftEnvelope(base: empty.baseFingerprint()),
          ),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_deletes_macro
            BEFORE DELETE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated delete failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () =>
                db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_macro'),
          );
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await tester.pump();
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        final initialRevision = draftCubit.revision.value.seq;
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        expect(macroCubit.createCalls, 1);
        expect(
          find.byKey(const ValueKey('macro-goal-reload-button')),
          findsNothing,
        );
        expect(find.text('Failed to create macro goal'), findsOneWidget);
        final stillThere = await tester.runAsync(() => draftRepo.read(scope));
        expect(stillThere?.value, isNotNull);

        await tester.runAsync(
          () => db!.execute('DROP TRIGGER IF EXISTS fail_draft_deletes_macro'),
        );
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await _pumpUntilFound(
          tester,
          find.byKey(const ValueKey('macro-goal-reload-button')),
        );
        expect(macroCubit.createCalls, 2);
        expect(draftCubit.revision.value.seq, greaterThan(initialRevision));
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );

    testWidgets(
      'DraftFormScaffold with consumesDraftInSave skips post-commit delete and notifies revision',
      (tester) async {
        final countingDao = _CountingInMemoryEditorDraftDao();
        final draftCubit = createInMemoryEditorDraftCubit(countingDao);
        addTearDown(draftCubit.close);
        const scope = 'food:new:consumes-in-save';
        var clearedCalls = 0;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                title: 'Create Food',
                scope: scope,
                isNew: true,
                baseFingerprint: 'b',
                isDirty: false,
                isBusy: false,
                formVersion: 0,
                consumesDraftInSave: true,
                encodeDraft: () => null,
                onRestoreDraft: (_) => true,
                onSave: () async => true,
                onDraftCleared: () => clearedCalls++,
                child: const Text('Editable Form'),
              ),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.text('Editable Form'));
        final initialRevision = draftCubit.revision.value.seq;
        countingDao.writeCalls = 0;
        countingDao.deleteCalls = 0;

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.pump();

        expect(countingDao.writeCalls, 0);
        expect(countingDao.deleteCalls, 0);
        expect(clearedCalls, 1);
        expect(draftCubit.revision.value.seq, initialRevision + 1);
        expect(draftCubit.revision.value.kind, 'food');
      },
    );

    testWidgets(
      'DraftFormScaffold flushes pending autosave before immediate invalid Save and shows Saving draft until written',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:immediate-invalid-save';
        final latestPayload = jsonEncode({
          'v': 1,
          'base': 'b',
          'items': {
            'details': {'name': 'Latest'},
            'form': {'name': 'Latest'},
          },
        });

        var dirty = false;
        var version = 0;
        var saveCalls = 0;
        Map<String, dynamic>? restoredJson;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              StatefulBuilder(
                builder: (context, setState) => DraftFormScaffold(
                  title: 'Create Food',
                  scope: scope,
                  isNew: true,
                  baseFingerprint: 'b',
                  isDirty: dirty,
                  isBusy: false,
                  formVersion: version,
                  encodeDraft: () => latestPayload,
                  onRestoreDraft: (json) {
                    restoredJson = json;
                    return true;
                  },
                  onSave: () async {
                    saveCalls++;
                    return false;
                  },
                  child: TextButton(
                    key: const ValueKey('make-latest-dirty'),
                    onPressed: () => setState(() {
                      dirty = true;
                      version++;
                    }),
                    child: const Text('Edit'),
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.text('Edit'));

        // Edit to start the 350ms debounced autosave and confirm cue says Saving draft...
        await tester.tap(find.byKey(const ValueKey('make-latest-dirty')));
        await tester.pump();
        expect(find.text('Unsaved changes · Saving draft...'), findsOneWidget);

        // Tap Save immediately BEFORE debounce elapses; validation fails (returns false).
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(saveCalls, 1);
        final stored = await tester.runAsync(() => draftRepo.read(scope));
        expect(stored?.value, latestPayload);
        expect(
          find.text('Unsaved changes · Draft saved locally'),
          findsOneWidget,
        );

        // Reentry restores the Latest draft snapshot.
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              DraftFormScaffold(
                key: UniqueKey(),
                title: 'Create Food',
                scope: scope,
                isNew: true,
                baseFingerprint: 'b',
                isDirty: false,
                isBusy: false,
                formVersion: 0,
                encodeDraft: () => null,
                onRestoreDraft: (json) {
                  restoredJson = json;
                  return true;
                },
                onSave: () async => false,
                child: const Text('Restored Editor'),
              ),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.text('Draft restored'));
        expect(restoredJson?['name'], 'Latest');
      },
    );

    testWidgets(
      'DraftFormScaffold keeps newest snapshot on failed Save even after transient draft write failure',
      (tester) async {
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(draftCubit.close);
        const scope = 'food:new:failed-save-retry-write';
        final oldPayload = jsonEncode({
          'v': 1,
          'base': 'b',
          'items': {
            'details': {'name': 'Old'},
            'form': {'name': 'Old'},
          },
        });
        final newestPayload = jsonEncode({
          'v': 1,
          'base': 'b',
          'items': {
            'details': {'name': 'Newest'},
            'form': {'name': 'Newest'},
          },
        });
        await tester.runAsync(() => draftRepo.write(scope, oldPayload));

        final db = await tester.runAsync(() => DatabaseHelper().db);
        await tester.runAsync(
          () => db!.execute('''
            CREATE TRIGGER fail_draft_updates_retry
            BEFORE UPDATE ON ${EditorDraft.table}
            BEGIN
              SELECT RAISE(ABORT, 'simulated update failure');
            END;
          '''),
        );
        addTearDown(() async {
          await tester.runAsync(
            () =>
                db!.execute('DROP TRIGGER IF EXISTS fail_draft_updates_retry'),
          );
        });

        var currentPayload = oldPayload;
        var dirty = false;
        var version = 0;
        var saveCalls = 0;

        await tester.pumpWidget(
          BlocProvider<EditorDraftCubit>.value(
            value: draftCubit,
            child: _wrapApp(
              StatefulBuilder(
                builder: (context, setState) => DraftFormScaffold(
                  title: 'Create Food',
                  scope: scope,
                  isNew: true,
                  baseFingerprint: 'b',
                  isDirty: dirty,
                  isBusy: false,
                  formVersion: version,
                  encodeDraft: () => currentPayload,
                  onRestoreDraft: (_) => true,
                  onSave: () async {
                    saveCalls++;
                    return false;
                  },
                  child: TextButton(
                    key: const ValueKey('edit-to-newest'),
                    onPressed: () => setState(() {
                      currentPayload = newestPayload;
                      dirty = true;
                      version++;
                    }),
                    child: const Text('Edit'),
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.text('Edit'));

        await tester.tap(find.byKey(const ValueKey('edit-to-newest')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(saveCalls, 1);
        expect(find.text('Could not save draft locally'), findsOneWidget);

        // Drop transient failure; rearmed debounce must write Newest to SQLite.
        await tester.runAsync(
          () => db!.execute('DROP TRIGGER IF EXISTS fail_draft_updates_retry'),
        );
        await tester.pump(const Duration(milliseconds: 450));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        final stored = await tester.runAsync(() => draftRepo.read(scope));
        expect(stored?.value, newestPayload);
      },
    );

    testWidgets(
      'MacroGoalEditScreen does not resurrect draft on dispose after immediate successful publish',
      (tester) async {
        const scope = 'macro_goal:new:inflight-publish';
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        final macroCubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        addTearDown(() async {
          await draftCubit.close();
          await macroCubit.close();
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
            ],
            child: _wrapApp(
              const MacroGoalEditScreen.create(draftScope: scope),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.byType(MacroGoalForm));

        // Edit the name field to arm a debounced autosave, then immediately tap Save.
        await tester.enterText(
          find.byType(TextFormField).first,
          'In-Flight Goal',
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();

        // Dispose editor and wait past the debounce interval.
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.pump(const Duration(milliseconds: 450));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        final db = await tester.runAsync(() => DatabaseHelper().db);
        final goals = await tester.runAsync(
          () => db!.query(
            WeekMacroGoal.table,
            where: '${WeekMacroGoalColumns.name.value} = ?',
            whereArgs: ['In-Flight Goal'],
          ),
        );
        expect(goals, hasLength(1));
        final remaining = await tester.runAsync(() => draftRepo.read(scope));
        expect(remaining?.value, isNull);
      },
    );
  });

  group('Finding #3: Recipe portion hydration & deleted portion resolution', () {
    testWidgets(
      'RecipeEditScreen hydrates stale cached food portions on draft restore and blocks Save while pending',
      (tester) async {
        const staleCachedOats = FoodDto(
          id: 1,
          name: 'Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 389,
          proteinBase: 17,
          carbsBase: 66,
          fatBase: 7,
          isFavorite: false,
          createdBy: CreatedBy.user,
          portions: [],
        );
        const hydratedOats = FoodDto(
          id: 1,
          name: 'Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 389,
          proteinBase: 17,
          carbsBase: 66,
          fatBase: 7,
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
        );

        final hydrationCompleter = Completer<List<FoodDto>>();
        final foodCubit = _StubFoodCubit(
          foods: const [staleCachedOats],
          hydrationCompleter: hydrationCompleter,
        );
        final recipeCubit = _StubRecipeCubit();
        final draftRepo = EditorDraftRepository();
        final draftCubit = EditorDraftCubit(draftRepo);
        addTearDown(foodCubit.close);
        addTearDown(recipeCubit.close);
        addTearDown(draftCubit.close);

        const scope = 'recipe:new:stale-portion';
        const restored = RecipeDraftSnapshot(
          name: 'Oatmeal',
          description: '',
          servingsYield: '1',
          items: [
            RecipeItemDraftSnapshot(foodId: 1, portionId: 10, amount: '2'),
          ],
        );
        await tester.runAsync(
          () => draftRepo.write(
            scope,
            restored.encodeDraftEnvelope(
              base: const RecipeDraftSnapshot(
                name: '',
                description: '',
                servingsYield: '1',
                items: [],
              ).baseFingerprint(),
            ),
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<FoodCubit>.value(value: foodCubit),
              BlocProvider<RecipeCubit>.value(value: recipeCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const RecipeEditScreen.create(draftScope: scope)),
          ),
        );
        await _pumpUntilFound(tester, find.byType(RecipeFormWidget));
        await tester.pump();

        // Hydration was requested for food 1 even though it was already cached.
        expect(foodCubit.requestedIds.expand((e) => e), contains(1));

        // AppBar Save button must be blocked while hydration is pending.
        final saveWhileLoading = tester.widget<AppTextButton>(
          find.byKey(const ValueKey('draft-form-save')),
        );
        expect(saveWhileLoading.isLoading, isTrue);
        expect(saveWhileLoading.onPressed, isNull);

        hydrationCompleter.complete(const [hydratedOats]);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('draft-form-save')));
        for (var i = 0; i < 40 && recipeCubit.createdInputs.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }

        expect(recipeCubit.createdInputs, hasLength(1));
        expect(recipeCubit.createdInputs.single.items.single.portionId, 10);
        expect(recipeCubit.createdInputs.single.items.single.amount, 2);
      },
    );

    testWidgets(
      'RecipeFormWidget blocks save on deleted portion until user explicitly selects Grams',
      (tester) async {
        const oatsWithoutPortion = FoodDto(
          id: 1,
          name: 'Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 389,
          proteinBase: 17,
          carbsBase: 66,
          fatBase: 7,
          isFavorite: false,
          createdBy: CreatedBy.user,
          portions: [],
        );
        final foodCubit = _StubFoodCubit(
          foods: const [oatsWithoutPortion],
          hydratedFoods: const [oatsWithoutPortion],
        );
        addTearDown(foodCubit.close);
        final formKey = GlobalKey<RecipeFormWidgetState>();
        RecipeInput? submitted;

        await tester.pumpWidget(
          BlocProvider<FoodCubit>.value(
            value: foodCubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: RecipeFormWidget(
                    key: formKey,
                    onSubmit: (input) => submitted = input,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        formKey.currentState!.applySnapshot(
          const RecipeDraftSnapshot(
            name: 'Legacy Oatmeal',
            description: '',
            servingsYield: '1',
            items: [
              RecipeItemDraftSnapshot(foodId: 1, portionId: 999, amount: '2'),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(formKey.currentState!.submit(), isFalse);
        await tester.pump();
        expect(submitted, isNull);
        expect(
          find.text('Portion removed — choose a unit or remove ingredient'),
          findsOneWidget,
        );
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
          '2',
        );

        await tester.tap(
          find.byKey(const ValueKey('recipe-form-item-portion-0')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Grams').last);
        await tester.pumpAndSettle();

        expect(formKey.currentState!.submit(), isTrue);
        expect(submitted, isNotNull);
        expect(submitted!.items.single.portionId, isNull);
        expect(submitted!.items.single.amount, 2);
      },
    );
  });

  group('Blocker #6: Warm-cached edit screen refreshes entity from SQLite', () {
    testWidgets(
      'ExerciseEditScreen.edit waits for refreshed entity instead of freezing stale cache',
      (tester) async {
        const stale = ExerciseDto(
          id: 5,
          name: 'Jog',
          description: '',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
          isFavorite: false,
          createdBy: CreatedBy.user,
          isCardioUnitLocked: false,
        );
        const fresh = ExerciseDto(
          id: 5,
          name: 'Jog Updated',
          description: '',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
          isFavorite: false,
          createdBy: CreatedBy.user,
          isCardioUnitLocked: true,
        );
        final cubit = _StubExerciseCubit(
          initialSelected: stale,
          refreshedExercise: fresh,
        );
        addTearDown(cubit.close);
        final draftCubit = EditorDraftCubit(EditorDraftRepository());
        addTearDown(draftCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: cubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const ExerciseEditScreen.edit(exerciseId: 5)),
          ),
        );
        await _pumpUntilFound(tester, find.byType(ExerciseForm));

        expect(find.text('Jog Updated'), findsOneWidget);
        final form = tester.widget<ExerciseForm>(find.byType(ExerciseForm));
        expect(form.allowCardioUnitEditing, isFalse);
      },
    );
  });

  group('Blocker #9: EquipmentDetailsScreen during delete', () {
    testWidgets(
      'EquipmentDetailsScreen does not render un-skeletonized placeholder name during delete',
      (tester) async {
        final deleteCompleter = Completer<bool>();
        const equipment = EquipmentDto(
          id: 9,
          name: 'Kettlebell',
          rarity: EquipmentRarity.common,
          createdBy: CreatedBy.user,
        );
        final cubit = _StubExerciseCubit(
          initialEquipment: equipment,
          deleteCompleter: deleteCompleter,
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(const EquipmentDetailsScreen(equipmentId: 9)),
          ),
        );
        await tester.pumpAndSettle();

        final deleteButton = find.text('DELETE');
        await tester.ensureVisible(deleteButton);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        final confirmDelete = find.text('DELETE').last;
        await tester.tap(confirmDelete);
        await tester.pump();
        await tester.pump();

        expect(find.text('Loading Equipment Name'), findsNothing);
        deleteCompleter.complete(false);
        await tester.pumpAndSettle();
      },
    );
  });

  group('Blockers #7, #8, #9: Cubit & Repository regression tests', () {
    test(
      'MacroTrackingCubit.getMacroGoal missing ID does not pollute state.error',
      () async {
        final cubit = MacroTrackingCubit(
          macroTrackingRepository: MacroTrackingRepository.create(),
        );
        addTearDown(cubit.close);

        final missing = await cubit.getMacroGoal(999999);
        expect(missing, isNull);
        expect(cubit.state.error, isNull);
      },
    );

    test('duplicateExercise/Food/Recipe preserve selected* and do not clobber isLoading', () async {
      final exRepo = ExerciseRepository.create();
      final exRes = await exRepo.createExercise(
        const ExerciseInput(
          name: 'Orig Ex',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(exRes.isOk(), isTrue);
      final exCubit = ExerciseCubit(exerciseRepository: exRepo);
      addTearDown(exCubit.close);
      exCubit.emit(
        exCubit.state.copyWith(
          selectedExercise: Nullable(exRes.value),
          isLoading: true,
        ),
      );
      final dupEx = await exCubit.duplicateExercise(exRes.value.id);
      expect(dupEx.value, isNotNull);
      expect(exCubit.state.selectedExercise?.id, exRes.value.id);
      expect(exCubit.state.isLoading, isTrue);

      final foodRepo = FoodRepository.create();
      final foodRes = await foodRepo.createFood(
        const FoodInput(
          name: 'Orig Food',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 100,
          proteinBase: 4,
          carbsBase: 20,
          fatBase: 1,
          portions: [],
        ),
      );
      expect(foodRes.isOk(), isTrue);
      final foodCubit = FoodCubit(foodRepository: foodRepo);
      addTearDown(foodCubit.close);
      foodCubit.emit(
        foodCubit.state.copyWith(
          selectedFood: Nullable(foodRes.value),
          isLoading: true,
        ),
      );
      final dupFood = await foodCubit.duplicateFood(foodRes.value.id);
      expect(dupFood.value, isNotNull);
      expect(foodCubit.state.selectedFood?.id, foodRes.value.id);
      expect(foodCubit.state.isLoading, isTrue);

      final recipeRepo = RecipeRepository.create();
      final recipeRes = await recipeRepo.createRecipe(
        RecipeInput(
          name: 'Orig Recipe',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: foodRes.value.id, amount: 100)],
        ),
      );
      expect(recipeRes.isOk(), isTrue);
      final recipeCubit = RecipeCubit(recipeRepository: recipeRepo);
      addTearDown(recipeCubit.close);
      recipeCubit.emit(
        recipeCubit.state.copyWith(
          selectedRecipe: Nullable(recipeRes.value),
          isLoading: true,
        ),
      );
      final dupRecipe = await recipeCubit.duplicateRecipe(recipeRes.value.id);
      expect(dupRecipe.value, isNotNull);
      expect(recipeCubit.state.selectedRecipe?.id, recipeRes.value.id);
      expect(recipeCubit.state.isLoading, isTrue);
    });

    test('ExerciseCubit.deleteEquipment does not underflow total and recovers when deletePicture throws', () async {
      final exRepo = ExerciseRepository.create();
      final eqRes = await exRepo.createEquipment(
        const EquipmentInput(
          name: 'Cold Equip',
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: 'missing.jpg'),
          ),
        ),
      );
      expect(eqRes.isOk(), isTrue);
      final cubit = ExerciseCubit(
        exerciseRepository: exRepo,
        localFileStorageService: LocalFileStorageService(
          directoryProvider: () async =>
              throw const FileSystemException('fs fail'),
        ),
      );
      addTearDown(cubit.close);
      cubit.emit(
        cubit.state.copyWith(
          selectedEquipment: Nullable(
            SelectedEquipment(
              equipment: eqRes.value,
              relatedExercises: const [],
            ),
          ),
        ),
      );

      final deleted = await cubit.deleteEquipment(eqRes.value.id);
      expect(deleted, isTrue);
      expect(cubit.state.equipmentPagination.total, 0);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.selectedEquipment, isNull);
    });

    test('updateExercise rejects CreatedBy.system exercises', () async {
      final exRepo = ExerciseRepository.create();
      final createdRes = await exRepo.createExercise(
        const ExerciseInput(
          name: 'Built-in Bench',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
        CreatedBy.system,
      );
      expect(createdRes.isOk(), isTrue);
      final id = createdRes.value.id;

      final updateRes = await exRepo.updateExercise(
        id,
        const ExerciseInput(
          name: 'Hacked Bench',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(updateRes.isErr(), isTrue);
      expect(updateRes.error.type, SingleErrorTypes.invalidInput);
      expect(
        updateRes.error.description,
        'Cannot modify machine-authored exercise',
      );

      final loaded = await exRepo.getExercise(id);
      expect(loaded.isOk(), isTrue);
      expect(loaded.value.name, 'Built-in Bench');
    });

    testWidgets(
      'ExerciseEditScreen.edit blocks editing CreatedBy.system exercises',
      (tester) async {
        const systemExercise = ExerciseDto(
          id: 42,
          name: 'Built-in Squat',
          description: '',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.legs,
            muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
          createdBy: CreatedBy.system,
        );
        final exerciseCubit = _StubExerciseCubit(
          refreshedExercise: systemExercise,
        );
        final draftCubit = createInMemoryEditorDraftCubit();
        addTearDown(exerciseCubit.close);
        addTearDown(draftCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const ExerciseEditScreen.edit(exerciseId: 42)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppEntityErrorScreen), findsOneWidget);
        expect(
          find.text(
            'Built-in exercises cannot be edited. Duplicate it to create an editable copy.',
          ),
          findsOneWidget,
        );
        expect(find.byType(ExerciseForm), findsNothing);
      },
    );

    testWidgets(
      'FoodEditScreen.edit rejects system food with error screen instead of form',
      (tester) async {
        const systemFood = FoodDto(
          id: 11,
          name: 'System Chicken Breast',
          category: FoodCategory.meatAndPoultry,
          servingSizeBaseGrams: 100,
          caloriesBase: 165,
          proteinBase: 31,
          carbsBase: 0,
          fatBase: 4,
          isFavorite: false,
          createdBy: CreatedBy.system,
        );
        final foodCubit = _StubFoodCubit(refreshedFood: systemFood);
        final draftCubit = createInMemoryEditorDraftCubit();
        addTearDown(foodCubit.close);
        addTearDown(draftCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<FoodCubit>.value(value: foodCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const FoodEditScreen.edit(foodId: 11)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppEntityErrorScreen), findsOneWidget);
        expect(
          find.text(
            'Built-in foods cannot be edited. Duplicate it to create an editable copy.',
          ),
          findsOneWidget,
        );
        expect(find.byType(FoodFormWidget), findsNothing);
        expect(find.byType(DraftFormScaffold), findsNothing);
      },
    );

    testWidgets(
      'RecipeEditScreen.edit rejects system recipe with error screen instead of form',
      (tester) async {
        const systemRecipe = RecipeDto(
          id: 22,
          name: 'System Oatmeal',
          servingsYield: 1,
          servingCalories: 300,
          servingProtein: 10,
          servingCarbs: 50,
          servingFat: 6,
          items: [],
          createdBy: CreatedBy.system,
        );
        final recipeCubit = _StubRecipeCubit(refreshedRecipe: systemRecipe);
        final foodCubit = _StubFoodCubit();
        final draftCubit = createInMemoryEditorDraftCubit();
        addTearDown(recipeCubit.close);
        addTearDown(foodCubit.close);
        addTearDown(draftCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<RecipeCubit>.value(value: recipeCubit),
              BlocProvider<FoodCubit>.value(value: foodCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: _wrapApp(const RecipeEditScreen.edit(recipeId: 22)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppEntityErrorScreen), findsOneWidget);
        expect(
          find.text(
            'Built-in recipes cannot be edited. Duplicate it to create an editable copy.',
          ),
          findsOneWidget,
        );
        expect(find.byType(RecipeFormWidget), findsNothing);
        expect(find.byType(DraftFormScaffold), findsNothing);
      },
    );
  });
}

extension on ExerciseDraftSnapshot {
  ExerciseDraftSnapshot copyWithName(String value) => ExerciseDraftSnapshot(
    type: type,
    name: value,
    description: description,
    videoUrl: videoUrl,
    muscleGroup: muscleGroup,
    primaryMuscles: primaryMuscles,
    secondaryMuscles: secondaryMuscles,
    weightProgress: weightProgress,
    cardioBaseMode: cardioBaseMode,
    cardioUnitType: cardioUnitType,
    cardioUnit: cardioUnit,
    equipmentIds: equipmentIds,
    difficulty: difficulty,
    isFavorite: isFavorite,
  );

  ExerciseDraftSnapshot copyWithMuscleGroup(
    MuscleGroup group,
    Set<Muscle> primary,
  ) => ExerciseDraftSnapshot(
    type: type,
    name: name,
    description: description,
    videoUrl: videoUrl,
    muscleGroup: group,
    primaryMuscles: primary,
    secondaryMuscles: secondaryMuscles,
    weightProgress: weightProgress,
    cardioBaseMode: cardioBaseMode,
    cardioUnitType: cardioUnitType,
    cardioUnit: cardioUnit,
    equipmentIds: equipmentIds,
    difficulty: difficulty,
    isFavorite: isFavorite,
  );

  ExerciseDraftSnapshot copyWithEquipmentIds(Set<int> ids) =>
      ExerciseDraftSnapshot(
        type: type,
        name: name,
        description: description,
        videoUrl: videoUrl,
        muscleGroup: muscleGroup,
        primaryMuscles: primaryMuscles,
        secondaryMuscles: secondaryMuscles,
        weightProgress: weightProgress,
        cardioBaseMode: cardioBaseMode,
        cardioUnitType: cardioUnitType,
        cardioUnit: cardioUnit,
        equipmentIds: ids,
        difficulty: difficulty,
        isFavorite: isFavorite,
      );
}
