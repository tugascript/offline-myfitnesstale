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

import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_weeks_editor.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_week_editor.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_day_editor.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_workout_row_editor.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/workout_plan_base_form.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_card.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';

void main() {
  Future<WorkoutPlanWeekDto> createWeekDto({
    int weekId = 1,
    int dayId = 1,
    int planWorkoutId = 1,
    int workoutId = 1,
    String workoutName = 'Workout',
    int workoutVersion = 1,
    int startWeek = 1,
    int endWeek = 1,
    bool isRestDay = false,
    List<WorkoutPlanWorkoutDto>? workouts,
  }) async {
    final workoutDto = WorkoutDto(
      id: workoutId,
      name: workoutName,
      version: workoutVersion,
      muscleGroups: const {},
      muscles: const TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{}),
      difficulty: Difficulty.beginner,
      isFavorite: false,
      totalSets: 0,
      totalReps: 0,
      editorType: EditorType.basic,
      createdBy: CreatedBy.user,
    );

    final effectiveWorkouts =
        workouts ??
        [
          WorkoutPlanWorkoutDto(
            id: planWorkoutId,
            planVersion: 1,
            position: 1,
            workoutId: workoutId,
            workout: workoutDto,
          ),
        ];

    return WorkoutPlanWeekDto(
      id: weekId,
      planVersion: 1,
      startWeek: startWeek,
      endWeek: endWeek,
      totalDays: isRestDay ? 0 : 1,
      totalWorkouts: isRestDay ? 0 : effectiveWorkouts.length,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [
        WorkoutPlanDayDto(
          id: dayId,
          planVersion: 1,
          day: 1,
          totalWorkouts: isRestDay ? 0 : effectiveWorkouts.length,
          isRestDay: isRestDay,
          planWorkouts: isRestDay ? [] : effectiveWorkouts,
        ),
      ],
    );
  }

  Widget buildHarness({
    required WorkoutPlanCubit cubit,
    required int workoutPlanId,
    required int currentVersion,
    WorkoutPlanScheduleType scheduleType = WorkoutPlanScheduleType.fixed,
    required List<WorkoutPlanWeekDto> initialWeeks,
  }) {
    final router = GoRouter(
      initialLocation: '/editor',
      routes: [
        GoRoute(
          path: '/editor',
          builder: (context, state) => Scaffold(
            body: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: cubit),
                BlocProvider(
                  create: (_) => WorkoutCubit(
                    workoutRepository: WorkoutRepository.create(),
                  ),
                ),
              ],
              child: Builder(
                builder: (context) {
                  return SingleChildScrollView(
                    child: WorkoutPlanWeeksEditor(
                      workoutPlanId: workoutPlanId,
                      currentVersion: currentVersion,
                      scheduleType: scheduleType,
                      initialWeeks: initialWeeks,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/workout-plans/:id',
          builder: (context, state) =>
              const Scaffold(body: Text('Plan details')),
        ),
      ],
    );

    return MaterialApp.router(routerConfig: router);
  }

  testWidgets('renders initial structure from initialWeeks', (tester) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final week = await createWeekDto();

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        initialWeeks: [week],
      ),
    );

    expect(find.byType(WorkoutPlanWeekEditor), findsOneWidget);
    expect(find.byType(WorkoutPlanDayEditor), findsOneWidget);

    await cubit.close();
  });

  testWidgets('invalid structure blocks save with validation message', (
    tester,
  ) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final invalidWeek = await createWeekDto(isRestDay: false, workouts: []);

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        initialWeeks: [invalidWeek],
      ),
    );

    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();

    expect(
      find.text('Workout days must include between 1 and 3 workouts'),
      findsOneWidget,
    );

    await cubit.close();
  });

  testWidgets('no-op save returns to plan details', (tester) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final week = await createWeekDto();

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        initialWeeks: [week],
      ),
    );

    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();

    expect(find.text('Plan details'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('cancel returns without saving', (tester) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final week = await createWeekDto();

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        initialWeeks: [week],
      ),
    );

    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();

    expect(find.text('Plan details'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('moving-days editor uses Cycle Days label and allows >7 days', (
    tester,
  ) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final baseWeek = await createWeekDto(startWeek: 1, endWeek: 2);
    final movingWeek = baseWeek.copyWith(
      scheduleMode: WorkoutPlanWeekScheduleMode.moving,
      days: [
        for (int i = 1; i <= 7; i++)
          baseWeek.days.first.copyWith(id: i, day: i),
      ],
    );

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        scheduleType: WorkoutPlanScheduleType.moving,
        initialWeeks: [movingWeek],
      ),
    );

    expect(find.text('Cycle Days'), findsOneWidget);
    // Expand the Cycle Days wrapper so Add Day button is visible
    await tester.tap(find.byIcon(Icons.calendar_today), warnIfMissed: false);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Add Day'));
    await tester.pumpAndSettle();
    expect(find.text('Add Day'), findsOneWidget);
    await tester.tap(find.text('Add Day'));
    await tester.pumpAndSettle();

    expect(find.text('1 - 8'), findsOneWidget);

    await cubit.close();
  });

  testWidgets('toggling OPTIONAL DAY cascades optionality to child workouts', (
    tester,
  ) async {
    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    final week = await createWeekDto();

    await tester.pumpWidget(
      buildHarness(
        cubit: cubit,
        workoutPlanId: 1,
        currentVersion: 1,
        initialWeeks: [week],
      ),
    );

    // Expand Days wrapper, then expand Day 1
    await tester.tap(find.byIcon(Icons.calendar_today), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_view_day), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('OPTIONAL DAY'), findsOneWidget);
    expect(find.text('Optional Workout'), findsOneWidget);

    await tester.tap(find.text('OPTIONAL DAY'));
    await tester.pumpAndSettle();

    expect(find.text('1 - 1 Workout (Optional)'), findsOneWidget);
    expect(find.text('Optional (inherited from day)'), findsOneWidget);

    await cubit.close();
  });

  testWidgets(
    'WorkoutPlanBaseForm syncs and locks scheduleType when canChangeScheduleType flips false',
    (tester) async {
      WorkoutPlanScheduleType? submittedScheduleType;

      Widget buildForm({required bool canChangeScheduleType}) {
        return MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WorkoutPlanBaseForm(
                isLoading: false,
                submitLabel: 'Save',
                initialName: 'My Plan',
                initialIsFavorite: false,
                initialDifficulty: Difficulty.beginner,
                initialScheduleType: WorkoutPlanScheduleType.fixed,
                canChangeScheduleType: canChangeScheduleType,
                onSubmit:
                    ({
                      required String name,
                      required bool isFavorite,
                      required Difficulty difficulty,
                      required WorkoutPlanScheduleType scheduleType,
                      String? description,
                    }) {
                      submittedScheduleType = scheduleType;
                    },
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildForm(canChangeScheduleType: true));
      expect(find.text('Fixed Weekly'), findsOneWidget);

      // Change dropdown to Moving Days before weeks are saved
      await tester.tap(find.text('Fixed Weekly'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Moving Days').last);
      await tester.pumpAndSettle();
      expect(find.text('Moving Days'), findsOneWidget);

      // Rebuild with canChangeScheduleType = false (simulating weeks added)
      await tester.pumpWidget(buildForm(canChangeScheduleType: false));
      await tester.pumpAndSettle();

      expect(
        find.text('Schedule type is locked once weeks have been added.'),
        findsOneWidget,
      );

      // Submit must send the locked initialScheduleType (fixed), not stale moving
      await tester.ensureVisible(find.byIcon(Icons.save));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();
      expect(submittedScheduleType, WorkoutPlanScheduleType.fixed);
    },
  );

  testWidgets(
    'WorkoutPlanCard renders Moving Days badge only for moving plans',
    (tester) async {
      final movingPlan = WorkoutPlanDto(
        id: 1,
        name: 'Rolling Split',
        currentVersion: 1,
        totalWeeks: 4,
        totalDays: 18,
        totalWorkouts: 18,
        difficulty: Difficulty.intermediate,
        scheduleType: WorkoutPlanScheduleType.moving,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      final fixedPlan = movingPlan.copyWith(
        id: 2,
        name: 'Weekly Split',
        scheduleType: WorkoutPlanScheduleType.fixed,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                WorkoutPlanCard(plan: movingPlan, onTap: () {}),
                WorkoutPlanCard(plan: fixedPlan, onTap: () {}),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Moving Days'), findsOneWidget);
    },
  );

  testWidgets(
    'fits workout-plan editor at 320px width and 2.0x text scale with usable workout row width',
    (tester) async {
      for (final scale in [1.0, 2.0]) {
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final cubit = WorkoutPlanCubit(
          workoutPlanRepository: WorkoutPlanRepository.create(),
        );
        addTearDown(cubit.close);
        final week = await createWeekDto(workoutName: 'Push Day');

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 844),
              textScaler: TextScaler.linear(scale),
            ),
            child: buildHarness(
              cubit: cubit,
              workoutPlanId: 1,
              currentVersion: 1,
              initialWeeks: [week],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Expand Days wrapper, then expand Day 1
        await tester.ensureVisible(find.byIcon(Icons.calendar_today));
        await tester.tap(
          find.byIcon(Icons.calendar_today),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byIcon(Icons.calendar_view_day));
        await tester.tap(
          find.byIcon(Icons.calendar_view_day),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        expect(find.text('Push Day'), findsOneWidget);
        final rowEditorFinder = find.byType(WorkoutPlanWorkoutRowEditor);
        expect(rowEditorFinder, findsOneWidget);
        expect(
          tester.getSize(rowEditorFinder).width,
          greaterThanOrEqualTo(180),
        );

        final handles = find.byIcon(Icons.drag_indicator);
        expect(handles, findsAtLeastNWidgets(3));
        for (final element in handles.evaluate()) {
          final inkOrBox = tester.getSize(
            find.ancestor(
              of: find.byWidget(element.widget),
              matching: find.byType(ReorderableDragStartListener),
            ),
          );
          expect(inkOrBox.width, greaterThanOrEqualTo(48));
          expect(inkOrBox.height, greaterThanOrEqualTo(48));
        }

        final removeButtons = find.bySemanticsLabel('Remove item');
        expect(removeButtons, findsAtLeastNWidgets(3));
        for (final element in removeButtons.evaluate()) {
          final size = tester.getSize(find.byWidget(element.widget));
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
      }
    },
  );
}
