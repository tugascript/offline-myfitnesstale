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

import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _FakeWorkoutCubit extends WorkoutCubit {
  final Map<int, WorkoutDto> _workouts = {
    1: const WorkoutDto(
      id: 1,
      name: 'System Push',
      muscleGroups: {},
      muscles: TargetMuscles(primary: {}, secondary: {}),
      difficulty: Difficulty.beginner,
      version: 1,
      isFavorite: true,
      totalSets: 0,
      totalReps: 0,
      editorType: EditorType.basic,
      createdBy: CreatedBy.system,
      sets: [],
    ),
    2: const WorkoutDto(
      id: 2,
      name: 'User Push',
      muscleGroups: {},
      muscles: TargetMuscles(primary: {}, secondary: {}),
      difficulty: Difficulty.beginner,
      version: 1,
      isFavorite: false,
      totalSets: 0,
      totalReps: 0,
      editorType: EditorType.basic,
      createdBy: CreatedBy.user,
      sets: [],
    ),
  };

  _FakeWorkoutCubit() : super(workoutRepository: WorkoutRepository.create());

  @override
  Future<void> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
  }) async {
    emit(
      state.copyWith(
        selectedWorkout: Nullable(_workouts[id]),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<DuplicateEntityOutcome<WorkoutDto>> duplicateWorkout(
    int id, {
    String? name,
  }) async {
    final source = _workouts[id]!;
    final resolvedName = (name == null || name.trim().isEmpty)
        ? '(Duplicated) ${source.name}'
        : name.trim();
    final duplicated = source.copyWith(
      id: 77,
      name: resolvedName,
      version: 1,
      isFavorite: false,
      createdBy: CreatedBy.user,
    );
    _workouts[77] = duplicated;
    return (value: duplicated, errorMessage: null);
  }
}

class _FakeWorkoutPlanCubit extends WorkoutPlanCubit {
  final Map<int, WorkoutPlanDto> _plans = {
    1: const WorkoutPlanDto(
      id: 1,
      name: 'System Plan',
      currentVersion: 1,
      totalWeeks: 0,
      totalDays: 0,
      totalWorkouts: 0,
      difficulty: Difficulty.beginner,
      isFavorite: true,
      createdBy: CreatedBy.system,
      weeks: [],
    ),
    2: const WorkoutPlanDto(
      id: 2,
      name: 'User Plan',
      currentVersion: 1,
      totalWeeks: 0,
      totalDays: 0,
      totalWorkouts: 0,
      difficulty: Difficulty.beginner,
      isFavorite: false,
      createdBy: CreatedBy.user,
      weeks: [],
    ),
  };

  _FakeWorkoutPlanCubit()
    : super(workoutPlanRepository: WorkoutPlanRepository.create());

  @override
  Future<void> getWorkoutPlan(int id, {bool isRefresh = false}) async {
    emit(
      state.copyWith(
        selectedWorkoutPlan: Nullable(_plans[id]),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<DuplicateEntityOutcome<WorkoutPlanDto>> duplicateWorkoutPlan(
    int id, {
    String? name,
  }) async {
    final source = _plans[id]!;
    final resolvedName = (name == null || name.trim().isEmpty)
        ? '(Duplicated) ${source.name}'
        : name.trim();
    final duplicated = source.copyWith(
      id: 88,
      name: resolvedName,
      currentVersion: 1,
      isFavorite: false,
      createdBy: CreatedBy.user,
    );
    _plans[88] = duplicated;
    return (value: duplicated, errorMessage: null);
  }
}

class _FakeWorkoutPlanRecordCubit extends WorkoutPlanRecordCubit {
  _FakeWorkoutPlanRecordCubit()
    : super(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );

  @override
  Future<void> getLatestActivePlanRecord() async {}
}

void main() {
  group('DuplicateEntityModal', () {
    testWidgets(
      'clear button hides when empty, clears typed text & error, and submits null on confirm',
      (tester) async {
        final submittedNames = <String?>[];
        var shouldFail = true;
        String? poppedResult;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    poppedResult = await showDuplicateEntityModal<String>(
                      context: context,
                      title: 'Duplicate Workout',
                      originalName: 'Push Day',
                      onDuplicate: (name) async {
                        submittedNames.add(name);
                        if (shouldFail) {
                          return (
                            value: null,
                            errorMessage:
                                'A workout with this name already exists',
                          );
                        }
                        return (
                          value: name ?? '(Duplicated) Push Day',
                          errorMessage: null,
                        );
                      },
                    );
                  },
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();

        // Clear button is hidden when input is empty
        expect(find.byTooltip('Clear'), findsNothing);

        // Type colliding custom name -> clear button appears; submit shows inline error
        await tester.enterText(
          find.byKey(const ValueKey('duplicate-entity-name-input')),
          '  Existing Name  ',
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Clear'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        expect(submittedNames, ['Existing Name']);
        expect(
          find.text('A workout with this name already exists'),
          findsOneWidget,
        );
        expect(find.byType(DuplicateEntityModal<String>), findsOneWidget);

        // Tap Clear button -> clears controller text, hides clear icon, clears error
        await tester.tap(find.byTooltip('Clear'));
        await tester.pumpAndSettle();
        expect(find.text('  Existing Name  '), findsNothing);
        expect(find.byTooltip('Clear'), findsNothing);
        expect(
          find.text('A workout with this name already exists'),
          findsNothing,
        );

        // Retry with blank input -> submits null and pops with default name
        shouldFail = false;
        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        expect(submittedNames, ['Existing Name', null]);
        expect(find.byType(DuplicateEntityModal<String>), findsNothing);
        expect(poppedResult, '(Duplicated) Push Day');
      },
    );

    testWidgets(
      'supports TextInputAction.done and blocks dismissal while submitting',
      (tester) async {
        final completer = Completer<DuplicateEntityOutcome<String>>();
        var callCount = 0;
        String? poppedResult;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    poppedResult = await showDuplicateEntityModal<String>(
                      context: context,
                      title: 'Duplicate Workout',
                      originalName: 'Pull Day',
                      onDuplicate: (name) {
                        callCount++;
                        return completer.future;
                      },
                    );
                  },
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('duplicate-entity-name-input')),
          'Pull Copy',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(callCount, 1);

        // Attempt to pop while submitting (simulates scrim tap / system back)
        final modalContext = tester.element(
          find.byType(DuplicateEntityModal<String>),
        );
        await Navigator.of(modalContext).maybePop();
        await tester.pump();
        expect(find.byType(DuplicateEntityModal<String>), findsOneWidget);

        // Complete request -> modal pops with result
        completer.complete((value: 'Pull Copy', errorMessage: null));
        await tester.pumpAndSettle();
        expect(find.byType(DuplicateEntityModal<String>), findsNothing);
        expect(poppedResult, 'Pull Copy');
      },
    );

    testWidgets('renders cleanly at 320px width and 2.0x text scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: DuplicateEntityModal<String>(
                title: 'Duplicate Workout Plan',
                originalName: 'Very Long Workout Plan Name',
                onDuplicate: (_) async => (value: 'done', errorMessage: null),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Detail screen duplication navigation', () {
    testWidgets(
      'WorkoutDetailScreen shows DUPLICATE for system workout, handles cancel, and pushReplaces on confirm',
      (tester) async {
        final cubit = _FakeWorkoutCubit();
        addTearDown(cubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/1',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (context, state) => WorkoutDetailScreen(
                workoutId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          BlocProvider<WorkoutCubit>.value(
            value: cubit,
            child: MaterialApp.router(
              theme: ThemeData.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('SYSTEM PUSH'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('DUPLICATE'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('DUPLICATE'), findsOneWidget);
        expect(find.text('EDIT'), findsNothing);
        expect(find.text('DELETE'), findsNothing);

        // Open and cancel modal via Close button -> stays on /workouts/1 with no snackbar
        await tester.ensureVisible(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workouts/1',
        );
        expect(find.textContaining('Duplicated '), findsNothing);

        // Open and confirm -> pushReplaces to /workouts/77 with snackbar
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workouts/77',
        );
        expect(find.textContaining('(DUPLICATED) SYSTEM PUSH'), findsOneWidget);
        expect(
          find.text('Duplicated "(Duplicated) System Push"'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'WorkoutDetailScreen shows DUPLICATE alongside EDIT and DELETE for user workout',
      (tester) async {
        final cubit = _FakeWorkoutCubit();
        addTearDown(cubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/2',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (context, state) => WorkoutDetailScreen(
                workoutId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          BlocProvider<WorkoutCubit>.value(
            value: cubit,
            child: MaterialApp.router(
              theme: ThemeData.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('DUPLICATE'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('DUPLICATE'), findsOneWidget);
        expect(find.text('EDIT'), findsOneWidget);
        expect(find.text('DELETE'), findsOneWidget);
      },
    );

    testWidgets(
      'WorkoutPlanDetailScreen shows DUPLICATE for system plan and pushReplaces to new detail screen',
      (tester) async {
        final planCubit = _FakeWorkoutPlanCubit();
        final recordCubit = _FakeWorkoutPlanRecordCubit();
        addTearDown(planCubit.close);
        addTearDown(recordCubit.close);

        final router = GoRouter(
          initialLocation: '/workout-plans/1',
          routes: [
            GoRoute(
              path: '/workout-plans/:id',
              builder: (context, state) => WorkoutPlanDetailScreen(
                workoutPlanId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
              BlocProvider<WorkoutPlanRecordCubit>.value(value: recordCubit),
            ],
            child: MaterialApp.router(
              theme: ThemeData.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('SYSTEM PLAN'), findsOneWidget);
        expect(find.text('START'), findsOneWidget);
        expect(find.text('HISTORY'), findsOneWidget);
        expect(find.text('DUPLICATE'), findsOneWidget);
        expect(find.text('EDIT'), findsNothing);
        expect(find.text('DELETE'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('DUPLICATE'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('duplicate-entity-name-input')),
          'My Custom Copy',
        );
        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workout-plans/88',
        );
        expect(find.textContaining('MY CUSTOM COPY'), findsOneWidget);
        expect(find.text('Duplicated "My Custom Copy"'), findsOneWidget);
      },
    );

    testWidgets(
      'DuplicateEntityModal recovers when onDuplicate throws an exception',
      (tester) async {
        var shouldThrow = true;
        WorkoutDto? resolved;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: AppElevatedButton(
                    label: 'OPEN',
                    onPressed: () async {
                      resolved = await showDuplicateEntityModal<WorkoutDto>(
                        context: context,
                        title: 'Duplicate Workout',
                        originalName: 'Push Day',
                        onDuplicate: (name) async {
                          if (shouldThrow) {
                            throw Exception('boom');
                          }
                          return const (
                            value: WorkoutDto(
                              id: 99,
                              name: '(Duplicated) Push Day',
                              muscleGroups: {},
                              muscles: TargetMuscles(
                                primary: {},
                                secondary: {},
                              ),
                              difficulty: Difficulty.beginner,
                              version: 1,
                              isFavorite: false,
                              totalSets: 0,
                              totalReps: 0,
                              editorType: EditorType.basic,
                              createdBy: CreatedBy.user,
                            ),
                            errorMessage: null,
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        // Modal remains open with error callout and button re-enabled
        expect(find.text('Failed to duplicate'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
          findsOneWidget,
        );
        expect(resolved, isNull);

        shouldThrow = false;
        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pumpAndSettle();

        expect(resolved?.id, 99);
        expect(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'WorkoutDetailScreen pushReplacement does not flash AppEntityErrorScreen mid-transition',
      (tester) async {
        final cubit = _FakeWorkoutCubit();
        addTearDown(cubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/1',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (context, state) => WorkoutDetailScreen(
                workoutId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          BlocProvider<WorkoutCubit>.value(
            value: cubit,
            child: MaterialApp.router(
              theme: ThemeData.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('DUPLICATE'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppEntityErrorScreen), findsNothing);

        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workouts/77',
        );
        expect(find.byType(AppEntityErrorScreen), findsNothing);
      },
    );

    testWidgets(
      'WorkoutPlanDetailScreen shows DUPLICATE alongside EDIT and DELETE for user plan, supports cancel, and does not flash error mid-transition',
      (tester) async {
        final planCubit = _FakeWorkoutPlanCubit();
        final recordCubit = _FakeWorkoutPlanRecordCubit();
        addTearDown(planCubit.close);
        addTearDown(recordCubit.close);

        final router = GoRouter(
          initialLocation: '/workout-plans/2',
          routes: [
            GoRoute(
              path: '/workout-plans/:id',
              builder: (context, state) => WorkoutPlanDetailScreen(
                workoutPlanId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
              BlocProvider<WorkoutPlanRecordCubit>.value(value: recordCubit),
            ],
            child: MaterialApp.router(
              theme: ThemeData.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('DUPLICATE'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('DUPLICATE'), findsOneWidget);
        expect(find.text('EDIT'), findsOneWidget);
        expect(find.text('DELETE'), findsOneWidget);

        // Cancel leaves current plan detail intact
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workout-plans/2',
        );
        expect(find.textContaining('Duplicated '), findsNothing);

        // Confirm -> mid-transition has zero AppEntityErrorScreen flash
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('duplicate-entity-confirm')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(AppEntityErrorScreen), findsNothing);

        await tester.pumpAndSettle();
        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/workout-plans/88',
        );
        expect(find.byType(AppEntityErrorScreen), findsNothing);
      },
    );
  });
}
