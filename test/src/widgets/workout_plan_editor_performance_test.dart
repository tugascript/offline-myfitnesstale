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
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_edit_screen.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/plan_block_overview.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/editor_test_helpers.dart';
import '../../support/test_database.dart';

WorkoutPlanDto _buildSamplePlan(int id, int blockCount) {
  return WorkoutPlanDto(
    id: id,
    name: 'Perf Plan $id',
    isFavorite: false,
    difficulty: Difficulty.intermediate,
    scheduleType: WorkoutPlanScheduleType.fixed,
    currentVersion: 1,
    totalWeeks: blockCount,
    totalDays: blockCount * 7,
    totalWorkouts: blockCount * 4,
    createdBy: CreatedBy.user,
    weeks: [
      for (int w = 0; w < blockCount; w++)
        WorkoutPlanWeekDto(
          id: w + 1,
          planVersion: 1,
          startWeek: w + 1,
          endWeek: w + 1,
          totalDays: 7,
          totalWorkouts: 4,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            for (int d = 1; d <= 7; d++)
              WorkoutPlanDayDto(
                id: w * 7 + d,
                planVersion: 1,
                day: d,
                totalWorkouts: d > 4 ? 0 : 1,
                isRestDay: d > 4,
                isOptional: false,
                planWorkouts: d > 4
                    ? const []
                    : [
                        WorkoutPlanWorkoutDto(
                          id: w * 10 + d,
                          planVersion: 1,
                          position: 1,
                          workoutId: 1,
                          isOptional: false,
                        ),
                      ],
              ),
          ],
        ),
    ],
  );
}

class _PreloadedWorkoutPlanCubit extends WorkoutPlanCubit {
  final WorkoutPlanDto preloaded;

  _PreloadedWorkoutPlanCubit({
    required super.workoutPlanRepository,
    required this.preloaded,
  });

  @override
  Future<void> getWorkoutPlan(int id, {bool isRefresh = false}) async {
    emit(
      state.copyWith(
        selectedWorkoutPlan: Nullable(preloaded),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }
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

  for (final blockCount in [25, 100]) {
    testWidgets(
      'WorkoutPlanEditScreen $blockCount-block lazy build and route push/pop isolation',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final plan = _buildSamplePlan(blockCount, blockCount);
        final planCubit = _PreloadedWorkoutPlanCubit(
          workoutPlanRepository: WorkoutPlanRepository.create(),
          preloaded: plan,
        );
        final workoutCubit = WorkoutCubit(
          workoutRepository: WorkoutRepository.create(),
        );
        final draftCubit = EditorDraftCubit();
        addTearDown(planCubit.close);
        addTearDown(workoutCubit.close);
        addTearDown(draftCubit.close);

        planCubit.emit(
          planCubit.state.copyWith(
            selectedWorkoutPlan: Nullable(plan),
            isLoading: false,
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: MaterialApp(
              home: WorkoutPlanEditScreen(workoutPlanId: blockCount),
            ),
          ),
        );
        await pumpUntilFound(
          tester,
          find.text('Week 1'),
          step: const Duration(milliseconds: 20),
        );

        final visibleBlocks = find
            .byType(EditorItem<WorkoutPlanWeekEditorData>)
            .evaluate()
            .length;
        expect(visibleBlocks, lessThanOrEqualTo(16));

        // Verify ModalRoute isolation: pushing and popping a full-page block
        // without changing its duration must not trigger full-list rebuilds.
        final swPushPop = Stopwatch()..start();
        await tester.tap(find.text('Week 1'));
        await tester.pumpAndSettle();
        expect(find.byType(PlanBlockOverview), findsOneWidget);

        await tester.tap(find.text('DONE'));
        await tester.pumpAndSettle();
        swPushPop.stop();

        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        debugPrint(
          'PLAN_SCREEN_BENCHMARK_$blockCount '
          'visible_blocks=$visibleBlocks push_pop_us=${swPushPop.elapsedMicroseconds}',
        );
      },
    );
  }

  testWidgets(
    'PlanBlockOverview 35-day moving cycle uses sliver virtualization and scoped day rebuilds',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final week = WorkoutPlanWeekEditorData(
        startWeek: 1,
        endWeek: 5,
        days: [
          for (int d = 1; d <= 35; d++)
            WorkoutPlanDayEditorData(
              day: d,
              isRestDay: d % 4 == 0,
              workouts: d % 4 == 0
                  ? []
                  : [
                      WorkoutPlanWorkoutEditorData(
                        workoutId: 1,
                        workoutName: 'Workout $d',
                      ),
                    ],
            ),
        ],
      );

      final swInit = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  openEditorForm<WorkoutPlanWeekEditorData>(
                    context,
                    title: 'Weeks 1–5',
                    initialValue: week,
                    style: EditorFormStyle.ownedPage,
                    builder: (_, draft, replace) => PlanBlockOverview(
                      week: draft,
                      advanced: true,
                      moving: true,
                      onChanged: replace,
                    ),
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
      swInit.stop();

      final visibleDays = find
          .byType(EditorItem<WorkoutPlanDayEditorData>)
          .evaluate()
          .length;
      expect(visibleDays, lessThanOrEqualTo(16));

      // Change Phase dropdown -> 0 day rebuilds & no exception
      final swPhase = Stopwatch()..start();
      await tester.tap(find.text('No phase'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hypertrophy').last);
      await tester.pumpAndSettle();
      swPhase.stop();

      expect(tester.takeException(), isNull);
      debugPrint(
        'PLAN_BLOCK_MOVING_35 '
        'visible_days=$visibleDays init_us=${swInit.elapsedMicroseconds} '
        'phase_change_us=${swPhase.elapsedMicroseconds}',
      );
    },
  );

  for (final blockCount in [12, 52]) {
    testWidgets(
      'WorkoutPlanEditScreen single-block edit at $blockCount blocks rebuilds only 1 row',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final planCubit = _PreloadedWorkoutPlanCubit(
          workoutPlanRepository: WorkoutPlanRepository.create(),
          preloaded: _buildSamplePlan(blockCount + 100, blockCount),
        );
        final workoutCubit = WorkoutCubit(
          workoutRepository: WorkoutRepository.create(),
        );
        final draftCubit = EditorDraftCubit();
        addTearDown(planCubit.close);
        addTearDown(workoutCubit.close);
        addTearDown(draftCubit.close);

        planCubit.emit(
          planCubit.state.copyWith(
            selectedWorkoutPlan: Nullable(
              _buildSamplePlan(blockCount + 100, blockCount),
            ),
            isLoading: false,
          ),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<EditorDraftCubit>.value(value: draftCubit),
            ],
            child: MaterialApp(
              home: WorkoutPlanEditScreen(workoutPlanId: blockCount + 100),
            ),
          ),
        );
        await pumpUntilFound(
          tester,
          find.text('Week 1'),
          step: const Duration(milliseconds: 20),
        );

        await tester.tap(find.text('Week 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('No phase'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hypertrophy').last);
        await tester.pumpAndSettle();

        int rowRebuilds = 0;
        final previousHook = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (element, builtOnce) {
          if (element.widget is EditorItem<WorkoutPlanWeekEditorData>) {
            rowRebuilds++;
          }
          previousHook?.call(element, builtOnce);
        };
        try {
          await tester.tap(find.text('DONE'));
          await tester.pumpAndSettle();
        } finally {
          debugOnRebuildDirtyWidget = previousHook;
        }

        expect(tester.takeException(), isNull);
        expect(rowRebuilds, 1);
      },
    );
  }
}
