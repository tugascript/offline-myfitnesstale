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
import 'package:myfitnesstale/src/data/repositories/core/dtos/paginated_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/macros/dtos/macro_tracking_dto.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_draft_codec.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/details/exercise_form.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/create_equipment_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/equipment_search_modal.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/screens/log_nutrition_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/set_exercise_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/sets_input.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

class _StubExerciseCubit extends ExerciseCubit {
  final bool failSelection;
  final Map<int, String> _catalog;
  int _nextId = 50;

  _StubExerciseCubit({
    Map<int, String> initialCatalog = const {},
    this.failSelection = false,
  }) : _catalog = Map<int, String>.of(initialCatalog),
       super(exerciseRepository: ExerciseRepository.create());

  @override
  Future<bool> getSelectionEquipments() async {
    emit(
      state.copyWith(
        isLoadingEquipmentsSelection: true,
        equipmentSelectionLoadFailed: false,
      ),
    );
    if (failSelection) {
      emit(
        state.copyWith(
          isLoadingEquipmentsSelection: false,
          hasLoadedEquipmentSelection: false,
          equipmentSelectionLoadFailed: true,
        ),
      );
      return false;
    }
    emit(
      state.copyWith(
        isLoadingEquipmentsSelection: false,
        hasLoadedEquipmentSelection: true,
        equipmentSelectionLoadFailed: false,
        equipmentSelection: Map<int, String>.of(_catalog),
      ),
    );
    return true;
  }

  @override
  Future<EquipmentDto?> createEquipmentInline(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    final dto = EquipmentDto(
      id: _nextId++,
      name: input.name,
      rarity: input.rarity,
      createdBy: createdBy,
      isFavorite: false,
    );
    _catalog[dto.id] = dto.name;
    if (state.hasLoadedEquipmentSelection ||
        state.equipmentSelection.isNotEmpty) {
      emit(
        state.copyWith(
          equipmentSelection: {...state.equipmentSelection, dto.id: dto.name},
        ),
      );
    }
    return dto;
  }

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = '',
    bool isFavorite = false,
  }) async {}
}

class _StubWorkoutCubit extends WorkoutCubit {
  _StubWorkoutCubit() : super(workoutRepository: WorkoutRepository.create());
}

class _StubFoodCubit extends FoodCubit {
  _StubFoodCubit() : super(foodRepository: FoodRepository.create());

  @override
  Future<({PaginatedDto<FoodDto>? page, ErrorState? error})> searchFoodsPage({
    String? search,
    FoodCategory? category,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = 20,
    int offset = 0,
  }) async {
    return (
      page: const PaginatedDto<FoodDto>(
        data: [
          FoodDto(
            id: 1,
            name: 'Oats',
            category: FoodCategory.grainsAndCereals,
            servingSizeBaseGrams: 100,
            caloriesBase: 389,
            proteinBase: 17,
            carbsBase: 66,
            fatBase: 7,
            createdBy: CreatedBy.user,
            isFavorite: false,
          ),
        ],
        total: 1,
        limit: 20,
        offset: 0,
      ),
      error: null,
    );
  }
}

class _StubRecipeCubit extends RecipeCubit {
  _StubRecipeCubit() : super(recipeRepository: RecipeRepository.create());

  @override
  Future<({PaginatedDto<RecipeDto>? page, ErrorState? error})>
  searchRecipesPage({
    String? search,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = 20,
    int offset = 0,
  }) async {
    return (
      page: const PaginatedDto<RecipeDto>(
        data: [],
        total: 0,
        limit: 20,
        offset: 0,
      ),
      error: null,
    );
  }
}

class _StubMacroCubit extends MacroTrackingCubit {
  _StubMacroCubit()
    : super(macroTrackingRepository: MacroTrackingRepository.create());

  @override
  Future<bool> logQuickFood(
    QuickFoodLogInput input, {
    DateTime? logTime,
    MealType mealType = MealType.snack,
    void Function(MealLogDto savedMeal)? onSaved,
  }) async => true;
}

Widget _wrapApp(Widget home, {TextScaler textScaler = TextScaler.noScaling}) {
  return MaterialApp(
    theme: ThemeData.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

void main() {
  final testDb = TestDatabase();

  setUpAll(() async {
    await testDb.initialize();
  });

  tearDownAll(() async {
    await testDb.destroy();
  });

  setUp(() async {
    await testDb.clearOnboardingTables();
  });

  group('Bug #1 — ExerciseForm mandatory Muscle Group callout', () {
    testWidgets(
      'shows Muscle Group * and info callout until a group is selected, sanitizing orphan muscles',
      (tester) async {
        final cubit = _StubExerciseCubit();
        addTearDown(cubit.close);
        final formKey = GlobalKey<ExerciseFormState>();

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
                    initialName: 'New Move',
                    initialDescription: null,
                    initialMuscleGroup: null,
                    initialPrimaryMuscles: const {Muscle.upperChest},
                    initialSecondaryMuscles: const {Muscle.triceps},
                    initialEquipmentIds: const {},
                    initialDifficulty: null,
                    initialIsFavorite: false,
                    onSubmit: ({
                      required name,
                      required description,
                      required videoUrl,
                      picture,
                      uploadedPictureBytes,
                      required details,
                      required equipmentIds,
                      required difficulty,
                      required isFavorite,
                    }) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Muscle Group *'), findsOneWidget);
        expect(
          find.byKey(
            const ValueKey('exercise-form-muscle-group-required-callout'),
          ),
          findsOneWidget,
        );
        expect(find.text('Primary Muscles'), findsNothing);
        expect(find.text('Secondary Muscles'), findsNothing);

        // Select a muscle group -> reveals Primary & Secondary muscle inputs.
        await tester.tap(find.text('Select Muscle Group'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Push').last);
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey('exercise-form-muscle-group-required-callout'),
          ),
          findsNothing,
        );
        expect(find.text('Primary Muscles'), findsOneWidget);
        expect(find.text('Secondary Muscles'), findsOneWidget);

        // Out-of-group secondary muscles stay preserved when muscleGroup != null.
        formKey.currentState!.applySnapshot(
          const ExerciseDraftSnapshot(
            type: ExerciseType.strength,
            name: 'Deadlift',
            description: '',
            videoUrl: '',
            picture: null,
            muscleGroup: MuscleGroup.legs,
            primaryMuscles: {Muscle.hamstrings},
            secondaryMuscles: {Muscle.lowerBack},
            equipmentIds: {},
            difficulty: null,
            weightProgress: ExerciseWeightProgress.positive,
            cardioBaseMode: CardioBaseMode.time,
            cardioUnitType: CardioUnitType.distance,
            cardioUnit: '',
            isFavorite: false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Lower Back'), findsOneWidget);
      },
    );
  });

  group('Bug #2 — EquipmentSearchModal & ExerciseCubit.createEquipmentInline', () {
    test('createEquipmentInline preserves selectedEquipment and skips unloaded list refresh; overlapping getSelectionEquipments never deadlocks', () async {
      final repo = ExerciseRepository.create();
      final existingRes = await repo.createEquipment(
        const EquipmentInput(name: 'Barbell', rarity: EquipmentRarity.common),
        CreatedBy.system,
      );
      expect(existingRes.isOk(), isTrue);
      final existingA = existingRes.value;

      final cubit = ExerciseCubit(exerciseRepository: repo);
      addTearDown(cubit.close);

      cubit.emit(
        cubit.state.copyWith(
          selectedEquipment: Nullable(
            SelectedEquipment(equipment: existingA, relatedExercises: []),
          ),
        ),
      );

      // Start an overlapping getSelectionEquipments() alongside createEquipmentInline.
      final loadFuture = cubit.getSelectionEquipments();
      final created = await cubit.createEquipmentInline(
        const EquipmentInput(name: 'Trap Bar', rarity: EquipmentRarity.rare),
      );
      final okLoaded = await loadFuture;

      expect(created, isNotNull);
      expect(created!.name, 'Trap Bar');
      expect(cubit.state.selectedEquipment?.equipment.id, existingA.id);
      expect(cubit.state.equipments, isEmpty);
      expect(okLoaded, isTrue);
      expect(cubit.state.isLoadingEquipmentsSelection, isFalse);
      expect(cubit.state.hasLoadedEquipmentSelection, isTrue);
      expect(cubit.state.equipmentSelection.values, contains('Trap Bar'));
    });

    test('getSelectionEquipments does not overwrite equipmentSelection with stale snapshot when mutations continue through retry', () async {
      final repo = ExerciseRepository.create();
      final cubit = ExerciseCubit(exerciseRepository: repo);
      addTearDown(cubit.close);

      var simulatedMutations = 0;
      var lastRequestId = 0;
      final sub = cubit.stream.listen((state) {
        if (state.isLoadingEquipmentsSelection &&
            state.equipmentSelectionRequestId != lastRequestId &&
            simulatedMutations < 2) {
          lastRequestId = state.equipmentSelectionRequestId;
          simulatedMutations++;
          final updatedSelection = Map<int, String>.of(
            cubit.state.equipmentSelection,
          )..[9000 + simulatedMutations] = 'Pending Gear $simulatedMutations';
          cubit.emit(
            cubit.state.copyWith(
              equipmentSelectionMutationVersion:
                  cubit.state.equipmentSelectionMutationVersion + 1,
              equipmentSelection: updatedSelection,
            ),
          );
        }
      });
      addTearDown(sub.cancel);

      final okLoaded = await cubit.getSelectionEquipments();

      expect(simulatedMutations, 2);
      expect(okLoaded, isFalse);
      expect(cubit.state.isLoadingEquipmentsSelection, isFalse);
      expect(cubit.state.hasLoadedEquipmentSelection, isFalse);
      expect(cubit.state.equipmentSelectionLoadFailed, isTrue);
      expect(cubit.state.equipmentSelection[9001], 'Pending Gear 1');
      expect(cubit.state.equipmentSelection[9002], 'Pending Gear 2');
    });

    testWidgets(
      'ExerciseForm renders Equipment section when catalog is empty, searches live, clears at 0ms, creates inline, and cancels cleanly',
      (tester) async {
        final cubit = _StubExerciseCubit(
          initialCatalog: const {1: 'Barbell', 2: 'Kettlebell'},
        );
        addTearDown(cubit.close);
        Set<int>? submittedIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Goblet Squat',
                    initialDescription: null,
                    initialMuscleGroup: MuscleGroup.legs,
                    initialPrimaryMuscles: const {Muscle.quadriceps},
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
                          submittedIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Equipment'), findsOneWidget);
        expect(find.text('No equipment selected'), findsOneWidget);

        Future<void> tapVisible(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tapVisible(
          find.byKey(const ValueKey('exercise-select-equipment-btn')),
        );
        expect(find.byType(EquipmentSearchModal), findsOneWidget);

        // Live debounced search filters to Kettlebell.
        await tester.enterText(
          find.byKey(const ValueKey('equipment-search-modal-input')),
          'kettle',
        );
        await tester.pump(const Duration(milliseconds: 260));
        await tester.pumpAndSettle();
        expect(find.text('Kettlebell'), findsOneWidget);
        expect(find.text('Barbell'), findsNothing);

        // Zero matches shows Clear Search button.
        await tester.enterText(
          find.byKey(const ValueKey('equipment-search-modal-input')),
          'zzzz',
        );
        await tester.pump(const Duration(milliseconds: 260));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('equipment-search-modal-clear-search-btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Barbell'), findsOneWidget);
        expect(find.text('Kettlebell'), findsOneWidget);

        // Select Kettlebell and tap Done.
        await tester.tap(find.byKey(const ValueKey('equipment-search-row-2')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('equipment-search-modal-apply-btn')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('exercise-equipment-chip-2')),
          findsOneWidget,
        );
        expect(find.text('EDIT EQUIPMENT (1)'), findsOneWidget);

        // Create inline directly from ExerciseForm -> auto-selected chip.
        await tapVisible(
          find.byKey(const ValueKey('exercise-create-equipment-btn')),
        );
        expect(find.byType(CreateEquipmentModal), findsOneWidget);
        await tester.enterText(
          find.descendant(
            of: find.byType(CreateEquipmentModal),
            matching: find.byType(TextFormField),
          ),
          'Sandbag',
        );
        await tester.tap(find.text('CREATE EQUIPMENT'));
        await tester.pumpAndSettle();
        expect(find.text('Sandbag'), findsOneWidget);
        expect(find.text('EDIT EQUIPMENT (2)'), findsOneWidget);

        // Cancel preserves selection.
        await tapVisible(
          find.byKey(const ValueKey('exercise-select-equipment-btn')),
        );
        await tester.tap(find.byKey(const ValueKey('equipment-search-row-1')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(EquipmentSearchModal),
            matching: find.byIcon(Icons.close),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('exercise-equipment-chip-1')),
          findsNothing,
        );

        await tapVisible(find.text('SAVE'));
        expect(submittedIds, containsAll(<int>[2, 50]));
      },
    );

    testWidgets(
      'Failed getSelectionEquipments shows Retry and preserves unknown IDs across EquipmentSearchModal Done',
      (tester) async {
        final cubit = _StubExerciseCubit(failSelection: true);
        addTearDown(cubit.close);
        Set<int>? submittedIds;

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseForm(
                    isLoading: false,
                    submitLabel: 'SAVE',
                    initialName: 'Row',
                    initialDescription: null,
                    initialMuscleGroup: MuscleGroup.pull,
                    initialPrimaryMuscles: const {Muscle.lats},
                    initialEquipmentIds: const {777},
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
                          submittedIds = equipmentIds;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 saved equipment item preserved'), findsOneWidget);
        expect(find.text('RETRY'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('exercise-select-equipment-btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('exercise-select-equipment-btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('equipment-search-modal-apply-btn')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('SAVE'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('SAVE'));
        await tester.pumpAndSettle();
        expect(submittedIds, equals({777}));
      },
    );

    testWidgets(
      'EquipmentSearchModal renders cleanly at 320px width and 2.0x text scale',
      (tester) async {
        final cubit = _StubExerciseCubit(
          initialCatalog: const {1: 'Adjustable Dumbbell', 2: 'Trap Bar'},
        );
        addTearDown(cubit.close);

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              const Scaffold(
                body: EquipmentSearchModal(initialSelectedIds: {1}),
              ),
              textScaler: const TextScaler.linear(2.0),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Adjustable Dumbbell'), findsNWidgets(2));
        expect(find.text('Trap Bar'), findsOneWidget);
      },
    );

    testWidgets(
      'EquipmentSearchModal keeps search results reachable at 320x480, 2.0x text scale, and 240px keyboard inset',
      (tester) async {
        final cubit = _StubExerciseCubit(
          initialCatalog: const {1: 'Adjustable Dumbbell', 2: 'Trap Bar'},
        );
        addTearDown(cubit.close);

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 480);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        Set<int>? returnedIds;
        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: cubit,
            child: _wrapApp(
              Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () async {
                      returnedIds = await showAppModal<Set<int>>(
                        context: context,
                        builder: (_) =>
                            const EquipmentSearchModal(initialSelectedIds: {1}),
                      );
                    },
                    child: const Text('OPEN'),
                  ),
                ),
              ),
              textScaler: const TextScaler.linear(2.0),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();

        final searchInput = find.byKey(
          const ValueKey('equipment-search-modal-input'),
        );
        await tester.tap(searchInput);
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.enterText(searchInput, 'Trap');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final listHeight = tester.getSize(find.byType(ListView)).height;
        expect(listHeight, greaterThan(0));

        final trapRow = find.byKey(const ValueKey('equipment-search-row-2'));
        expect(trapRow, findsOneWidget);
        await tester.tap(trapRow);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('equipment-search-modal-apply-btn')),
        );
        await tester.pumpAndSettle();

        expect(returnedIds, {1, 2});
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Bug #3 — AdvancedEditor bottom sheets & sheet-to-page promotion', () {
    testWidgets(
      'Standard group opens in AppBottomSheet and promotes to dirty full page when switched to Super',
      (tester) async {
        final workoutCubit = _StubWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        const benchPress = ExerciseDto(
          id: 1,
          name: 'Bench Press',
          description: '',
          createdBy: CreatedBy.system,
          isFavorite: false,
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: _wrapApp(
              const Scaffold(
                body: AdvancedEditor(
                  header: Text('Header'),
                  workoutId: 1,
                  skipResume: true,
                  initialSets: [
                    WorkoutSetDto(
                      id: 1,
                      position: 1,
                      setType: WorkoutSetType.standard,
                      minSets: 3,
                      recommendedRestSecs: 90,
                      totalExercises: 1,
                      totalReps: 30,
                      exercises: [
                        WorkoutSetExerciseDto(
                          id: 10,
                          position: 1,
                          minReps: 8,
                          maxReps: 12,
                          exerciseId: 1,
                          toMaxReps: false,
                          exercise: benchPress,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        // Standard opens in AppBottomSheet.
        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);

        // Switch Set Type to Super -> promotes to full page with title 'Super' and dirty guard.
        await tester.tap(
          find
              .descendant(
                of: find.byType(AppBottomSheet),
                matching: find.text('Standard'),
              )
              .last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Super').last);
        await tester.pumpAndSettle();

        expect(find.byType(AppBottomSheet), findsNothing);
        expect(find.text('Super'), findsOneWidget);

        // Navigating back prompts Discard changes? because initialDirty is true.
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsOneWidget);
      },
    );

    testWidgets(
      'Standard group sheet guards unsaved edits on Back, Close, swipe, and barrier dismissal',
      (tester) async {
        final workoutCubit = _StubWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        const benchPress = ExerciseDto(
          id: 1,
          name: 'Bench Press',
          description: '',
          createdBy: CreatedBy.system,
          isFavorite: false,
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: _wrapApp(
              const Scaffold(
                body: AdvancedEditor(
                  header: Text('Header'),
                  workoutId: 1,
                  skipResume: true,
                  initialSets: [
                    WorkoutSetDto(
                      id: 1,
                      position: 1,
                      setType: WorkoutSetType.standard,
                      minSets: 3,
                      recommendedRestSecs: 90,
                      totalExercises: 1,
                      totalReps: 30,
                      exercises: [
                        WorkoutSetExerciseDto(
                          id: 10,
                          position: 1,
                          minReps: 8,
                          maxReps: 12,
                          exerciseId: 1,
                          toMaxReps: false,
                          exercise: benchPress,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        // Clean Back closes directly without a confirmation dialog.
        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsNothing);
        expect(find.byType(AppBottomSheet), findsNothing);

        // Edit Sets from 3 to 5.
        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        final setsInput = tester.widget<SetsInput>(
          find.descendant(
            of: find.byType(AppBottomSheet),
            matching: find.byType(SetsInput),
          ),
        );
        setsInput.onSetsChanged!(5, 5);
        await tester.pumpAndSettle();

        // Barrier tap and downward drag must not bypass the guard while dirty.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);
        await tester.drag(find.byType(AppBottomSheet), const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);

        // System Back prompts discard; Keep editing retains 5.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsOneWidget);
        await tester.tap(find.text('KEEP EDITING'));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);
        expect(
          tester
              .widget<SetsInput>(
                find.descendant(
                  of: find.byType(AppBottomSheet),
                  matching: find.byType(SetsInput),
                ),
              )
              .initialMinSets,
          5,
        );

        // Close button also prompts discard; Discard restores 3.
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsOneWidget);
        await tester.tap(find.text('DISCARD'));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsNothing);

        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SetsInput>(
                find.descendant(
                  of: find.byType(AppBottomSheet),
                  matching: find.byType(SetsInput),
                ),
              )
              .initialMinSets,
          3,
        );

        // Edit to 5 and Done commits once.
        tester
            .widget<SetsInput>(
              find.descendant(
                of: find.byType(AppBottomSheet),
                matching: find.byType(SetsInput),
              ),
            )
            .onSetsChanged!(5, 5);
        await tester.pumpAndSettle();
        await tester.tap(find.text('DONE'));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsNothing);

        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SetsInput>(
                find.descendant(
                  of: find.byType(AppBottomSheet),
                  matching: find.byType(SetsInput),
                ),
              )
              .initialMinSets,
          5,
        );
      },
    );

    testWidgets(
      'Multi-exercise group row sheet guards unsaved edits on Back, swipe, and barrier dismissal',
      (tester) async {
        final workoutCubit = _StubWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        const benchPress = ExerciseDto(
          id: 1,
          name: 'Bench Press',
          description: '',
          createdBy: CreatedBy.system,
          isFavorite: false,
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );
        const row = ExerciseDto(
          id: 2,
          name: 'Barbell Row',
          description: '',
          createdBy: CreatedBy.system,
          isFavorite: false,
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.pull,
            muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: _wrapApp(
              const Scaffold(
                body: AdvancedEditor(
                  header: Text('Header'),
                  workoutId: 1,
                  skipResume: true,
                  initialSets: [
                    WorkoutSetDto(
                      id: 1,
                      position: 1,
                      setType: WorkoutSetType.superSet,
                      minSets: 3,
                      recommendedRestSecs: 90,
                      totalExercises: 2,
                      totalReps: 20,
                      exercises: [
                        WorkoutSetExerciseDto(
                          id: 10,
                          position: 1,
                          minReps: 8,
                          maxReps: 12,
                          exerciseId: 1,
                          toMaxReps: false,
                          exercise: benchPress,
                        ),
                        WorkoutSetExerciseDto(
                          id: 11,
                          position: 2,
                          minReps: 8,
                          maxReps: 12,
                          exerciseId: 2,
                          toMaxReps: false,
                          exercise: row,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();

        // Open Super group page, then tap Bench Press row to open sheet.
        await tester.tap(find.text('Super').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bench Press').first);
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);

        // Clean Back closes sheet directly.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsNothing);
        expect(find.byType(AppBottomSheet), findsNothing);

        // Reopen, edit reps to mark dirty, then check guard.
        await tester.tap(find.text('Bench Press').first);
        await tester.pumpAndSettle();
        tester
            .widget<SetExerciseEditor>(
              find.descendant(
                of: find.byType(AppBottomSheet),
                matching: find.byType(SetExerciseEditor),
              ),
            )
            .onRepsChanged!(6, 10, false);
        await tester.pumpAndSettle();

        // Barrier tap & swipe must not dismiss while dirty.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);
        await tester.drag(find.byType(AppBottomSheet), const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsOneWidget);

        // System Back prompts discard; Discard closes sheet cleanly.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('DISCARD CHANGES?'), findsOneWidget);
        await tester.tap(find.text('DISCARD'));
        await tester.pumpAndSettle();
        expect(find.byType(AppBottomSheet), findsNothing);
      },
    );
  });

  group('Bug #4 — LogNutritionScreen keyboard resize & tab switching', () {
    testWidgets(
      'keeps Quick Add Name focus and text across viewInsets resize around 420px and tab round-trip',
      (tester) async {
        final macroCubit = _StubMacroCubit();
        final foodCubit = _StubFoodCubit();
        final recipeCubit = _StubRecipeCubit();
        addTearDown(macroCubit.close);
        addTearDown(foodCubit.close);
        addTearDown(recipeCubit.close);

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(412, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
              BlocProvider<FoodCubit>.value(value: foodCubit),
              BlocProvider<RecipeCubit>.value(value: recipeCubit),
            ],
            child: _wrapApp(
              LogNutritionScreen(selectedDate: DateTime(2026, 6, 15)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tab round-trip: Food -> Recipe -> Quick Add -> Food -> Quick Add.
        await tester.tap(find.text('Recipe'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quick Add'));
        await tester.pumpAndSettle();

        final nameFieldFinder = find.byKey(
          const ValueKey('quick-add-name-input'),
        );
        await tester.tap(nameFieldFinder);
        await tester.enterText(nameFieldFinder, 'Chicken Bowl');
        await tester.pumpAndSettle();

        // Simulate Android adjustResize shrinking maxHeight below 420 and back.
        tester.view.viewInsets = const FakeViewPadding(bottom: 420);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester
              .widget<TextFormField>(
                find.descendant(
                  of: nameFieldFinder,
                  matching: find.byType(TextFormField),
                ),
              )
              .controller!
              .text,
          'Chicken Bowl',
        );

        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Returning to Food and back to Quick Add must not crash and must preserve draft.
        await tester.tap(find.text('Food'));
        await tester.pumpAndSettle();
        expect(find.text('Oats'), findsOneWidget);
        await tester.tap(find.text('Quick Add'));
        await tester.pumpAndSettle();
        expect(find.text('Chicken Bowl'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly with unpinned tabs on 320x480 viewport at 2.0x text scale with keyboard open',
      (tester) async {
        final macroCubit = _StubMacroCubit();
        final foodCubit = _StubFoodCubit();
        final recipeCubit = _StubRecipeCubit();
        addTearDown(macroCubit.close);
        addTearDown(foodCubit.close);
        addTearDown(recipeCubit.close);

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 480);
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<MacroTrackingCubit>.value(value: macroCubit),
              BlocProvider<FoodCubit>.value(value: foodCubit),
              BlocProvider<RecipeCubit>.value(value: recipeCubit),
            ],
            child: _wrapApp(
              LogNutritionScreen(selectedDate: DateTime(2026, 6, 15)),
              textScaler: const TextScaler.linear(2.0),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final header = tester.widget<SliverPersistentHeader>(
          find.byType(SliverPersistentHeader),
        );
        expect(header.pinned, isFalse);
      },
    );
  });
}
