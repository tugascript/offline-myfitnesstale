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

import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plans_list_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workouts_list_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';

import '../../support/editor_test_helpers.dart';
import '../../support/test_database.dart';

class _FakeWorkoutCubit extends WorkoutCubit {
  _FakeWorkoutCubit() : super(workoutRepository: WorkoutRepository.create());

  @override
  Future<void> getWorkouts({
    String? name,
    Difficulty? difficulty,
    MuscleGroup? muscleGroup,
    int? limit,
    int? offset,
    bool isFavorite = false,
    CreatedBy? createdBy,
    ExerciseType type = ExerciseType.strength,
  }) async {}
}

class _FakeWorkoutPlanCubit extends WorkoutPlanCubit {
  _FakeWorkoutPlanCubit()
    : super(workoutPlanRepository: WorkoutPlanRepository.create());

  @override
  Future<void> getWorkoutPlans({
    String? name,
    Difficulty? difficulty,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int? limit,
    int? offset,
  }) async {}
}

Future<List<String>> _pumpWorkoutsList(
  WidgetTester tester,
  WorkoutCubit cubit,
) async {
  final pushedLocations = <String>[];
  final router = GoRouter(
    initialLocation: '/workouts',
    routes: [
      GoRoute(path: '/workouts', builder: (_, _) => const WorkoutsScreen()),
      GoRoute(
        path: '/workouts/:id/edit',
        builder: (_, state) {
          pushedLocations.add(state.uri.toString());
          return Scaffold(
            body: Text('Edit Workout ${state.pathParameters['id']}'),
          );
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              ProfileCubit(profileRepository: ProfileRepository.create()),
        ),
        BlocProvider(
          create: (_) =>
              ExerciseCubit(exerciseRepository: ExerciseRepository.create()),
        ),
        BlocProvider<WorkoutCubit>.value(value: cubit),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return pushedLocations;
}

Future<List<String>> _pumpWorkoutPlansList(
  WidgetTester tester,
  WorkoutPlanCubit cubit,
) async {
  final pushedLocations = <String>[];
  final router = GoRouter(
    initialLocation: '/workout-plans',
    routes: [
      GoRoute(
        path: '/workout-plans',
        builder: (_, _) => const WorkoutPlanListScreen(),
      ),
      GoRoute(
        path: '/workout-plans/:id/edit',
        builder: (_, state) {
          pushedLocations.add(state.uri.toString());
          return Scaffold(
            body: Text('Edit Plan ${state.pathParameters['id']}'),
          );
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<WorkoutPlanCubit>.value(value: cubit),
        BlocProvider(
          create: (_) =>
              ProfileCubit(profileRepository: ProfileRepository.create()),
        ),
        BlocProvider(
          create: (_) =>
              ExerciseCubit(exerciseRepository: ExerciseRepository.create()),
        ),
        BlocProvider<WorkoutCubit>(create: (_) => _FakeWorkoutCubit()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return pushedLocations;
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets('New workout opens an unpublished editor', (tester) async {
    final cubit = _FakeWorkoutCubit();
    addTearDown(cubit.close);
    final pushedLocations = await _pumpWorkoutsList(tester, cubit);

    await tester.tap(find.byKey(const ValueKey('workout-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Push Day',
    );
    await tester.ensureVisible(find.text('CREATE WORKOUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE WORKOUT'));
    await pumpUntilFound(tester, find.text('Exercises'), maxAttempts: 40);

    expect(pushedLocations, isEmpty);
    expect(find.text('ADD EXERCISE'), findsOneWidget);
  });

  testWidgets('New workout plan opens an unpublished editor', (tester) async {
    final cubit = _FakeWorkoutPlanCubit();
    addTearDown(cubit.close);
    final pushedLocations = await _pumpWorkoutPlansList(tester, cubit);

    await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Hypertrophy Block',
    );
    await tester.ensureVisible(find.text('CREATE WORKOUT PLAN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE WORKOUT PLAN'));
    await pumpUntilFound(tester, find.text('Week Blocks'), maxAttempts: 40);

    expect(pushedLocations, isEmpty);
    expect(find.text('ADD BLOCK'), findsOneWidget);
  });

  testWidgets('Unpublished workout can be cancelled without a library entry', (
    tester,
  ) async {
    final cubit = _FakeWorkoutCubit();
    addTearDown(cubit.close);
    final pushedLocations = await _pumpWorkoutsList(tester, cubit);

    await tester.tap(find.byKey(const ValueKey('workout-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Push Day',
    );
    await tester.ensureVisible(find.text('CREATE WORKOUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE WORKOUT'));
    await pumpUntilFound(tester, find.text('Exercises'), maxAttempts: 40);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('workout-add')), findsOneWidget);
    expect(pushedLocations, isEmpty);
  });

  testWidgets('Unpublished plan can be cancelled without a library entry', (
    tester,
  ) async {
    final cubit = _FakeWorkoutPlanCubit();
    addTearDown(cubit.close);
    final pushedLocations = await _pumpWorkoutPlansList(tester, cubit);

    await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Hypertrophy Block',
    );
    await tester.ensureVisible(find.text('CREATE WORKOUT PLAN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE WORKOUT PLAN'));
    await pumpUntilFound(tester, find.text('Week Blocks'), maxAttempts: 40);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('workout-plan-add')), findsOneWidget);
    expect(pushedLocations, isEmpty);
  });

  testWidgets(
    'Unpublished workout supports editing header name and upgrading Basic to Advanced while keeping exercises',
    (tester) async {
      final cubit = _FakeWorkoutCubit();
      addTearDown(cubit.close);
      await _pumpWorkoutsList(tester, cubit);

      await tester.tap(find.byKey(const ValueKey('workout-add')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Cool Workout',
      );
      await tester.ensureVisible(find.text('CREATE WORKOUT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CREATE WORKOUT'));
      await pumpUntilFound(tester, find.text('Exercises'), maxAttempts: 40);

      expect(find.text('Cool Workout'), findsOneWidget);
      expect(find.text('Basic'), findsOneWidget);
      expect(find.text('ADD EXERCISE'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('workout-header-edit')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Name',
        ),
        'Cooler Workout',
      );
      await tester.tap(find.byKey(const ValueKey('workout-form-editor-type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advanced').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('UPDATE WORKOUT'));
      await tester.tap(find.text('UPDATE WORKOUT'));
      await pumpUntilFound(tester, find.text('Set Groups'), maxAttempts: 40);

      expect(find.text('Cooler Workout'), findsOneWidget);
      expect(find.text('Advanced'), findsOneWidget);
      expect(find.text('ADD GROUP'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    },
  );

  testWidgets('Unpublished plan supports editing header name', (tester) async {
    final cubit = _FakeWorkoutPlanCubit();
    addTearDown(cubit.close);
    await _pumpWorkoutPlansList(tester, cubit);

    await tester.tap(find.byKey(const ValueKey('workout-plan-add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Spring Block',
    );
    await tester.ensureVisible(find.text('CREATE WORKOUT PLAN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE WORKOUT PLAN'));
    await pumpUntilFound(tester, find.text('Week Blocks'), maxAttempts: 40);

    expect(find.text('Spring Block'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('workout-plan-header-edit')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Name',
      ),
      'Summer Block',
    );
    await tester.ensureVisible(find.text('UPDATE WORKOUT PLAN'));
    await tester.tap(find.text('UPDATE WORKOUT PLAN'));
    await tester.pumpAndSettle();

    expect(find.text('Summer Block'), findsOneWidget);
  });
}
