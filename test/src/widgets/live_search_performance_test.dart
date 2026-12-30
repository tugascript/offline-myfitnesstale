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
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_search_form.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/set_exercise_search_modal.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _TrackingSelectionExerciseCubit extends ExerciseCubit {
  _TrackingSelectionExerciseCubit()
    : super(exerciseRepository: ExerciseRepository.create());

  void seedInitialStrength() {
    final item = ExerciseDto(
      id: 1,
      name: 'Bench Press',
      description: 'Chest press',
      details: const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
      difficulty: Difficulty.beginner,
      isFavorite: false,
      createdBy: CreatedBy.system,
    );
    emit(
      state.copyWith(
        exerciseSelection: [item],
        selectionExercisesRequestId: 1,
        lastCompletedSelectionRequestId: 1,
        isSelectionLoading: false,
      ),
    );
  }

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    String? name,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    bool isFavorite = false,
  }) async {
    final nextId = state.selectionExercisesRequestId + 1;
    emit(
      state.copyWith(
        selectionExercisesRequestId: nextId,
        isSelectionLoading: true,
        error: const Nullable(null),
      ),
    );
  }

  void failSelectionSearch() {
    emit(
      state.copyWith(
        isSelectionLoading: false,
        error: const Nullable(
          ErrorState(type: 'operationFailure', description: 'Search failed'),
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
    'LiveSearchField debounces 10 rapid keystrokes into 1 submit with zero parent rebuilds',
    (tester) async {
      var parentBuilds = 0;
      final submitted = <String>[];

      Widget buildApp() => MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              parentBuilds++;
              return FoodSearchForm(
                isLoading: false,
                initialName: '',
                initialCategory: null,
                initialIsFavorite: false,
                onSubmit:
                    ({
                      required String name,
                      required FoodCategory? category,
                      required bool isFavorite,
                    }) {
                      submitted.add(name);
                    },
              );
            },
          ),
        ),
      );

      await tester.pumpWidget(buildApp());
      await tester.pump();
      final buildsAfterMount = parentBuilds;

      final input = find.byKey(const ValueKey('foods-search-input'));
      for (final ch in ['b', 'e', 'n', 'c', 'h', 'p', 'r', 'e', 's', 's']) {
        final current = tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text;
        await tester.enterText(input, '$current$ch');
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(submitted, isEmpty, reason: 'debounce must coalesce rapid typing');
      expect(
        parentBuilds,
        buildsAfterMount,
        reason: 'rapid typing must not rebuild parent widget',
      );

      await tester.pump(const Duration(milliseconds: 250));
      expect(submitted, ['benchpress']);
    },
  );

  testWidgets(
    'keyboard Search submits immediately (bypassing duplicate guard) and keeps focus free to retry',
    (tester) async {
      final submitted = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FoodSearchForm(
              isLoading: false,
              initialName: '',
              initialCategory: null,
              initialIsFavorite: false,
              onSubmit:
                  ({
                    required String name,
                    required FoodCategory? category,
                    required bool isFavorite,
                  }) {
                    submitted.add(name);
                  },
            ),
          ),
        ),
      );
      await tester.pump();

      final input = find.byKey(const ValueKey('foods-search-input'));
      await tester.enterText(input, 'oat');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(submitted, ['oat']);

      // Explicit keyboard Search retries even when text is unchanged.
      await tester.enterText(input, 'oat');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(submitted, ['oat', 'oat']);
    },
  );

  testWidgets(
    'LiveSearchResultsFrame keeps child mounted while toggling isRefreshing and never flashes Skeletonizer',
    (tester) async {
      final childKey = GlobalKey();

      Widget frame(bool refreshing) => MaterialApp(
        home: Scaffold(
          body: LiveSearchResultsFrame(
            isRefreshing: refreshing,
            hasItems: true,
            progressBarKey: const ValueKey('refresh-bar'),
            child: SizedBox(
              key: childKey,
              height: 200,
              child: const Text('Existing Item'),
            ),
          ),
        ),
      );

      await tester.pumpWidget(frame(false));
      final initialState = childKey.currentContext;
      expect(find.byKey(const ValueKey('refresh-bar')), findsNothing);
      expect(find.byType(AppSkeleton), findsNothing);

      await tester.pumpWidget(frame(true));
      expect(childKey.currentContext, same(initialState));
      expect(find.byKey(const ValueKey('refresh-bar')), findsOneWidget);
      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, 0.55);
      expect(find.byType(AppSkeleton), findsNothing);
    },
  );

  testWidgets(
    'disposing a search form cancels pending Debouncer timer cleanly',
    (tester) async {
      final submitted = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FoodSearchForm(
              isLoading: false,
              initialName: '',
              initialCategory: null,
              initialIsFavorite: false,
              onSubmit:
                  ({
                    required String name,
                    required FoodCategory? category,
                    required bool isFavorite,
                  }) {
                    submitted.add(name);
                  },
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('foods-search-input')),
        'abc',
      );
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(submitted, isEmpty);
    },
  );

  testWidgets(
    'LiveSearchResultsFrame dims stale rows without progress bar when isStale is true',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveSearchResultsFrame(
              isRefreshing: false,
              isStale: true,
              hasItems: true,
              progressBarKey: ValueKey('stale-bar'),
              child: Text('Stale Item'),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('stale-bar')), findsNothing);
      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, 0.55);
      final ignore = tester.widget<IgnorePointer>(
        find
            .ancestor(
              of: find.byType(Opacity),
              matching: find.byType(IgnorePointer),
            )
            .first,
      );
      expect(ignore.ignoring, isTrue);
    },
  );

  testWidgets(
    'SetExerciseSearchModal shows LiveSearchResultsFrame while refreshing over existing results and stops progress bar on error',
    (tester) async {
      final cubit = _TrackingSelectionExerciseCubit()..seedInitialStrength();
      addTearDown(cubit.close);

      await tester.pumpWidget(
        BlocProvider<ExerciseCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: SetExerciseSearchModal(
                isLoading: false,
                onExerciseSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Now in-flight refresh over existing strength item.
      expect(cubit.state.isSelectionLoading, isTrue);
      expect(find.byType(AppLinearProgressBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(LiveSearchResultsFrame),
          matching: find.byType(AppSkeleton),
        ),
        findsNothing,
      );

      // Fail search: progress bar disappears, rows stay dimmed as stale.
      cubit.failSelectionSearch();
      await tester.pump();
      expect(find.byType(AppLinearProgressBar), findsNothing);
      final frame = tester.widget<LiveSearchResultsFrame>(
        find.byType(LiveSearchResultsFrame),
      );
      expect(frame.isRefreshing, isFalse);
      expect(frame.isStale, isTrue);
    },
  );

  testWidgets(
    'CommonEntitySearchForm cancels pending debounce when showMuscleGroup flips within 250ms',
    (tester) async {
      final submitted = <String>[];
      Widget buildForm({required bool showMuscleGroup}) => MaterialApp(
        home: Scaffold(
          body: CommonEntitySearchForm(
            nameLabel: 'Workouts',
            isLoading: false,
            initialName: 'run',
            initialDifficulty: null,
            initialMuscleGroup: null,
            initialIsFavorite: false,
            initialCreatedBy: null,
            showMuscleGroup: showMuscleGroup,
            onSubmit:
                ({
                  required String name,
                  required Difficulty? difficulty,
                  required MuscleGroup? muscleGroup,
                  required int? equipmentId,
                  required bool isFavourite,
                  required CreatedBy? createdBy,
                }) {
                  submitted.add(name);
                },
          ),
        ),
      );

      await tester.pumpWidget(buildForm(showMuscleGroup: true));
      await tester.pump();
      await tester.enterText(find.byType(TextFormField), 'runs');
      await tester.pump(const Duration(milliseconds: 100));

      // Flip tab before debounce fires.
      await tester.pumpWidget(buildForm(showMuscleGroup: false));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        submitted,
        isEmpty,
        reason: 'showMuscleGroup transition must cancel pending debounce timer',
      );
    },
  );

  testWidgets(
    'FoodSearchForm ignores echoed initialName so newer keystrokes and debounce survive',
    (tester) async {
      final submitted = <String>[];
      Widget buildForm({required String initialName}) => MaterialApp(
        home: Scaffold(
          body: FoodSearchForm(
            isLoading: false,
            initialName: initialName,
            initialCategory: null,
            initialIsFavorite: false,
            onSubmit:
                ({
                  required String name,
                  required FoodCategory? category,
                  required bool isFavorite,
                }) {
                  submitted.add(name);
                },
          ),
        ),
      );

      await tester.pumpWidget(buildForm(initialName: ''));
      await tester.pump();

      final input = find.byKey(const ValueKey('foods-search-input'));
      await tester.enterText(input, 'oat');
      await tester.pump(const Duration(milliseconds: 300));
      expect(submitted, ['oat']);

      // User types another character before the echoed rebuild arrives.
      await tester.enterText(input, 'oats');
      await tester.pump(const Duration(milliseconds: 50));

      // Echoed rebuild from the first submit ('oat') arrives.
      await tester.pumpWidget(buildForm(initialName: 'oat'));
      await tester.pump();

      final text = tester
          .widget<TextFormField>(find.byType(TextFormField))
          .controller!
          .text;
      expect(text, 'oats');

      // Pending debounce for 'oats' must still fire.
      await tester.pump(const Duration(milliseconds: 250));
      expect(submitted, ['oat', 'oats']);
    },
  );

  testWidgets(
    'FoodSearchForm ignores echoed initialCategory so a second filter change is not reverted',
    (tester) async {
      final submitted = <FoodCategory?>[];
      Widget buildForm({required FoodCategory? initialCategory}) => MaterialApp(
        home: Scaffold(
          body: FoodSearchForm(
            isLoading: false,
            initialName: '',
            initialCategory: initialCategory,
            initialIsFavorite: false,
            onSubmit:
                ({
                  required String name,
                  required FoodCategory? category,
                  required bool isFavorite,
                }) {
                  submitted.add(category);
                },
          ),
        ),
      );

      await tester.pumpWidget(buildForm(initialCategory: null));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('foods-filters-toggle')));
      await tester.pumpAndSettle();

      // First filter change.
      await tester.tap(find.byKey(const ValueKey('foods-filter-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meat and Poultry').last);
      await tester.pumpAndSettle();
      expect(submitted, [FoodCategory.meatAndPoultry]);

      // Second filter change before rebuild from the first arrives.
      await tester.tap(find.byKey(const ValueKey('foods-filter-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fruits').last);
      await tester.pumpAndSettle();
      expect(submitted, [FoodCategory.meatAndPoultry, FoodCategory.fruits]);

      // Echoed rebuild from the first submit arrives.
      await tester.pumpWidget(
        buildForm(initialCategory: FoodCategory.meatAndPoultry),
      );
      await tester.pump();

      // Control must remain on the user's latest choice.
      expect(find.text('Fruits'), findsOneWidget);
      expect(find.text('Meat and Poultry'), findsNothing);
    },
  );
}
