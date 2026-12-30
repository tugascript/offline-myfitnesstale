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
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercises_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_state.dart';
import 'package:myfitnesstale/src/ui/foods/screens/foods_screen.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/states/food_state.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/in_memory_editor_draft_cubit.dart';

class _FoodCall {
  final String? search;
  final FoodCategory? category;
  final bool isFavorite;
  final int offset;
  final int limit;

  const _FoodCall({
    required this.search,
    required this.category,
    required this.isFavorite,
    required this.offset,
    required this.limit,
  });
}

List<FoodDto> _buildFoods(
  int count, {
  int startId = 1,
  String prefix = 'Food',
}) {
  return List<FoodDto>.generate(count, (i) {
    final id = startId + i;
    return FoodDto(
      id: id,
      name: '$prefix $id',
      category: FoodCategory.fruits,
      servingSizeBaseGrams: 100,
      caloriesBase: 100,
      proteinBase: 2,
      carbsBase: 20,
      fatBase: 1,
      isFavorite: false,
      createdBy: CreatedBy.system,
      portions: const [],
    );
  });
}

class _ControllableFoodCubit extends FoodCubit {
  final List<_FoodCall> calls = [];
  bool failNext = false;
  List<FoodDto>? nextItems;
  int nextTotal = 60;

  _ControllableFoodCubit({
    required List<FoodDto> initialFoods,
    required FoodPagination initialPagination,
  }) : super(foodRepository: FoodRepository.create()) {
    emit(
      state.copyWith(
        foods: initialFoods,
        foodPagination: initialPagination,
        activeFoodsQuery: Nullable(initialPagination),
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
    final resolvedFavorite = isFavorite ?? false;
    calls.add(
      _FoodCall(
        search: search,
        category: category,
        isFavorite: resolvedFavorite,
        offset: offset,
        limit: limit,
      ),
    );

    final trimmed = (search ?? '').trim();
    final query = FoodPagination(
      name: trimmed,
      category: category,
      isFavorite: resolvedFavorite,
      total: state.foodPagination.total,
      limit: limit,
      offset: offset,
    );
    final loadKind = offset == 0 ? ListLoadKind.replace : ListLoadKind.append;

    emit(
      state.copyWith(
        pendingFoodsQuery: Nullable(query),
        pendingFoodsLoadKind: Nullable(loadKind),
        activeFoodsQuery: Nullable(query),
        error: const Nullable(null),
      ),
    );

    if (failNext) {
      failNext = false;
      emit(
        state.copyWith(
          pendingFoodsQuery: const Nullable(null),
          pendingFoodsLoadKind: const Nullable(null),
          error: const Nullable(
            ErrorState(type: 'operationFailure', description: 'Read failed'),
          ),
        ),
      );
      return;
    }

    final pageItems = nextItems ?? _buildFoods(limit, startId: offset + 1);
    final merged = offset == 0 ? pageItems : [...state.foods, ...pageItems];
    final committed = query.copyWith(total: nextTotal, offset: offset);
    emit(
      state.copyWith(
        foods: merged,
        foodPagination: committed,
        activeFoodsQuery: Nullable(committed),
        pendingFoodsQuery: const Nullable(null),
        pendingFoodsLoadKind: const Nullable(null),
        error: const Nullable(null),
      ),
    );
  }
}

class _ExerciseCall {
  final String? name;
  final ExerciseType type;
  final int offset;

  const _ExerciseCall({
    required this.name,
    required this.type,
    required this.offset,
  });
}

class _ControllableExerciseCubit extends ExerciseCubit {
  final List<_ExerciseCall> calls = [];
  bool failNext = false;

  _ControllableExerciseCubit()
    : super(exerciseRepository: ExerciseRepository.create()) {
    final initial = List<ExerciseDto>.generate(
      20,
      (i) => ExerciseDto(
        id: i + 1,
        name: 'Strength ${i + 1}',
        description: 'Strength exercise',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        difficulty: Difficulty.beginner,
        isFavorite: false,
        createdBy: CreatedBy.system,
      ),
    );
    const pagination = ExercisePagination(
      name: '',
      type: ExerciseType.strength,
      isFavorite: false,
      total: 40,
      limit: 20,
      offset: 0,
    );
    emit(
      state.copyWith(
        exercises: initial,
        exercisePagination: pagination,
        activeExercisesQuery: const Nullable(pagination),
        equipmentSelection: const {1: 'Barbell'},
      ),
    );
  }

  @override
  Future<void> getExercises({
    String? name,
    ExerciseType type = ExerciseType.strength,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    Difficulty? difficulty,
    int? equipmentId,
    bool isFavourite = false,
    CreatedBy? createdBy,
    int? limit,
    int? offset,
  }) async {
    final resolvedLimit = limit ?? 20;
    final resolvedOffset = offset ?? 0;
    calls.add(_ExerciseCall(name: name, type: type, offset: resolvedOffset));

    final query = ExercisePagination(
      name: (name ?? '').trim(),
      type: type,
      muscleGroup: muscleGroup,
      cardioBaseMode: cardioBaseMode,
      cardioUnitType: cardioUnitType,
      difficulty: difficulty,
      equipmentId: equipmentId,
      isFavorite: isFavourite,
      createdBy: createdBy,
      total: state.exercisePagination.total,
      limit: resolvedLimit,
      offset: resolvedOffset,
    );
    final loadKind = resolvedOffset == 0
        ? ListLoadKind.replace
        : ListLoadKind.append;

    emit(
      state.copyWith(
        pendingExercisesQuery: Nullable(query),
        pendingExercisesLoadKind: Nullable(loadKind),
        activeExercisesQuery: Nullable(query),
        error: const Nullable(null),
      ),
    );

    if (failNext) {
      failNext = false;
      emit(
        state.copyWith(
          pendingExercisesQuery: const Nullable(null),
          pendingExercisesLoadKind: const Nullable(null),
          error: const Nullable(
            ErrorState(type: 'operationFailure', description: 'Read failed'),
          ),
        ),
      );
      return;
    }

    final committed = query.copyWith(total: 40, offset: resolvedOffset);
    emit(
      state.copyWith(
        exercisePagination: committed,
        activeExercisesQuery: Nullable(committed),
        pendingExercisesQuery: const Nullable(null),
        pendingExercisesLoadKind: const Nullable(null),
        error: const Nullable(null),
      ),
    );
  }
}

void main() {
  testWidgets(
    'FoodsScreen marks failed replacement stale, blocks scroll append, retries active query at offset 0, and re-enables append',
    (tester) async {
      final cubit = _ControllableFoodCubit(
        initialFoods: _buildFoods(30),
        initialPagination: const FoodPagination(
          name: '',
          total: 60,
          limit: 30,
          offset: 0,
        ),
      );
      final drafts = createInMemoryEditorDraftCubit();
      addTearDown(cubit.close);
      addTearDown(drafts.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>.value(value: drafts),
          ],
          child: const MaterialApp(home: FoodsScreen()),
        ),
      );
      await tester.pump();

      // Trigger a failing replacement search for 'banana'.
      cubit.failNext = true;
      await tester.enterText(
        find.byKey(const ValueKey('foods-search-input')),
        'banana',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(cubit.calls.length, 1);
      expect(cubit.calls.single.search, 'banana');
      expect(cubit.calls.single.offset, 0);
      expect(cubit.state.isFoodsStale, isTrue);

      // Old rows must be dimmed and blocked via LiveSearchResultsFrame.
      final frame = tester.widget<LiveSearchResultsFrame>(
        find.byKey(const ValueKey('foods-search-results-frame')),
      );
      expect(frame.isStale, isTrue);
      expect(find.byKey(const ValueKey('foods-search-retry')), findsOneWidget);

      // Input text must remain 'banana'.
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'banana',
      );

      // Jumping to bottom must NOT trigger an append for the old query.
      final listView = tester.widget<ListView>(find.byType(ListView).first);
      listView.controller!.jumpTo(
        listView.controller!.position.maxScrollExtent,
      );
      await tester.pump();
      expect(cubit.calls.length, 1);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'banana',
      );

      // Explicit retry replays 'banana' at offset 0.
      cubit.nextItems = _buildFoods(30, startId: 101, prefix: 'Banana');
      cubit.nextTotal = 60;
      await tester.tap(find.byKey(const ValueKey('foods-search-retry')));
      await tester.pump();

      expect(cubit.calls.length, 2);
      expect(cubit.calls.last.search, 'banana');
      expect(cubit.calls.last.offset, 0);
      expect(cubit.state.isFoodsStale, isFalse);
      expect(find.byKey(const ValueKey('foods-search-retry')), findsNothing);

      // Once recovered, scrolling DOES append page 2 for 'banana'.
      cubit.nextItems = _buildFoods(30, startId: 131, prefix: 'Banana');
      listView.controller!.jumpTo(
        listView.controller!.position.maxScrollExtent,
      );
      await tester.pump();
      expect(cubit.calls.length, 3);
      expect(cubit.calls.last.search, 'banana');
      expect(cubit.calls.last.offset, 30);
    },
  );

  testWidgets(
    'FoodsScreen same-query append failure keeps existing page usable and not stale',
    (tester) async {
      final cubit = _ControllableFoodCubit(
        initialFoods: _buildFoods(30),
        initialPagination: const FoodPagination(
          name: '',
          total: 60,
          limit: 30,
          offset: 0,
        ),
      );
      final drafts = createInMemoryEditorDraftCubit();
      addTearDown(cubit.close);
      addTearDown(drafts.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<FoodCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>.value(value: drafts),
          ],
          child: const MaterialApp(home: FoodsScreen()),
        ),
      );
      await tester.pump();

      cubit.failNext = true;
      await cubit.getFoods(limit: 30, offset: 30);
      await tester.pump();

      expect(cubit.state.isFoodsStale, isFalse);
      final frame = tester.widget<LiveSearchResultsFrame>(
        find.byKey(const ValueKey('foods-search-results-frame')),
      );
      expect(frame.isStale, isFalse);
      expect(find.byKey(const ValueKey('foods-search-retry')), findsNothing);
    },
  );

  testWidgets(
    'ExercisesListScreen failed strength-to-cardio switch keeps cardio tab selected, marks rows stale, and retries cardio at offset 0',
    (tester) async {
      final cubit = _ControllableExerciseCubit();
      final drafts = createInMemoryEditorDraftCubit();
      addTearDown(cubit.close);
      addTearDown(drafts.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ExerciseCubit>.value(value: cubit),
            BlocProvider<EditorDraftCubit>.value(value: drafts),
          ],
          child: const MaterialApp(home: ExercisesListScreen()),
        ),
      );
      await tester.pump();

      cubit.failNext = true;
      await tester.tap(find.text('Cardio'));
      await tester.pump();

      expect(cubit.calls.length, 1);
      expect(cubit.calls.single.type, ExerciseType.cardio);
      expect(cubit.calls.single.offset, 0);
      expect(cubit.state.isExercisesStale, isTrue);

      // Selected tab must remain Cardio (not revert to Strength).
      final toggle = tester.widget<ExerciseTypeToggle>(
        find.byKey(const ValueKey('exercise-search-type-toggle')),
      );
      expect(toggle.selectedType, ExerciseType.cardio);

      // Old strength rows are stale and blocked.
      final frame = tester.widget<LiveSearchResultsFrame>(
        find.byKey(const ValueKey('exercises-search-results-frame')),
      );
      expect(frame.isStale, isTrue);
      expect(
        find.byKey(const ValueKey('exercises-search-retry')),
        findsOneWidget,
      );

      // Retry replays Cardio at offset 0.
      await tester.tap(find.byKey(const ValueKey('exercises-search-retry')));
      await tester.pump();
      expect(cubit.calls.length, 2);
      expect(cubit.calls.last.type, ExerciseType.cardio);
      expect(cubit.calls.last.offset, 0);
      expect(cubit.state.isExercisesStale, isFalse);
    },
  );
}
