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
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/undo_skip_plan_slot_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/states/workout_plan_record_state.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_plan_actions.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_plan_app_bar_menu.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_plan_progress_summary.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_workout_plan_content.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_workout_plan_schedule_card.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_weeks_strip.dart';

import '../../support/test_database.dart';

class _UndoTrackingPlanRecordCubit extends WorkoutPlanRecordCubit {
  _UndoTrackingPlanRecordCubit({
    required super.workoutPlanRecordRepository,
    required super.workoutPlanRepository,
    required super.workoutRecordRepository,
  });

  int skipWeekCalls = 0;
  int undoCalls = 0;
  List<UndoSkipPlanSlotInput> lastUndoSlots = const [];
  WorkoutPlanRecordDto? skippedRecordToEmit;
  WorkoutPlanRecordDto? initialRecordToRestore;

  void seedState(WorkoutPlanRecordState next) => emit(next);

  @override
  Future<bool> skipPlanWeek({
    required int workoutPlanRecordId,
    required int week,
    required Map<int, List<WorkoutPlanWorkoutDto>> workoutsByDay,
    Map<int, List<WorkoutPlanWorkoutRecordDto>> existingRecordsByDay = const {},
  }) async {
    skipWeekCalls++;
    if (skippedRecordToEmit != null) {
      emit(
        state.copyWith(
          currentPlanRecord: state.currentPlanRecord.copyWith(
            currentPlanRecord: Nullable(skippedRecordToEmit),
          ),
        ),
      );
    }
    return true;
  }

  @override
  Future<bool> undoSkipPlanSlots({
    required int workoutPlanRecordId,
    required int week,
    required List<UndoSkipPlanSlotInput> slots,
  }) async {
    undoCalls++;
    lastUndoSlots = slots;
    if (initialRecordToRestore != null) {
      emit(
        state.copyWith(
          currentPlanRecord: state.currentPlanRecord.copyWith(
            currentPlanRecord: Nullable(initialRecordToRestore),
          ),
        ),
      );
    }
    return true;
  }
}

void main() {
  group('repository skip undo', () {
    final testDatabase = TestDatabase();

    setUpAll(() async {
      await testDatabase.initialize();
    });

    tearDown(() async {
      await testDatabase.clearWorkoutPlanTables();
    });

    tearDownAll(() async {
      await testDatabase.destroy();
    });

    test('WorkoutPlanRecordRepository.undoSkipPlanSlots atomically reverts newly-skipped and previously in-progress workouts', () async {
      final db = await testDatabase.db;
      final exId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(name: 'Squat'),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.legs,
          muscles: TargetMuscles(primary: {Muscle.glutes}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final workoutId = await db.insert(
        Workout.table,
        Workout.create(
          name: 'Leg Day',
          muscleGroups: const {MuscleGroup.legs},
          muscles: const TargetMuscles(primary: {Muscle.glutes}, secondary: {}),
          difficulty: Difficulty.intermediate,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      final setId = await db.insert(
        WorkoutSet.table,
        WorkoutSet.create(
          workoutId: workoutId,
          workoutVersion: 1,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
        ).toMap(),
      );
      await db.insert(
        WorkoutSetExercise.table,
        WorkoutSetExercise.create(
          workoutId: workoutId,
          workoutVersion: 1,
          workoutSetId: setId,
          position: 1,
          exerciseId: exId,
          minReps: 8,
          maxReps: 10,
        ).toMap(),
      );

      final planId = await db.insert(
        WorkoutPlan.table,
        WorkoutPlan.create(
          name: 'Strength Plan',
          difficulty: Difficulty.intermediate,
          totalWeeks: 1,
          totalWorkouts: 2,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      final weekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: planId,
          planVersion: 1,
          phase: WorkoutPhase.hypertrophy,
          startWeek: 1,
          endWeek: 1,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        ).toMap(),
      );
      final day1Id = await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
          isRestDay: false,
        ).toMap(),
      );
      final day2Id = await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          planVersion: 1,
          day: 2,
          totalWorkouts: 1,
          isRestDay: false,
        ).toMap(),
      );
      await db.insert(
        WorkoutPlanWorkout.table,
        WorkoutPlanWorkout.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          workoutPlanDayId: day1Id,
          planVersion: 1,
          position: 1,
          workoutId: workoutId,
        ).toMap(),
      );
      await db.insert(
        WorkoutPlanWorkout.table,
        WorkoutPlanWorkout.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          workoutPlanDayId: day2Id,
          planVersion: 1,
          position: 1,
          workoutId: workoutId,
        ).toMap(),
      );

      final repo = WorkoutPlanRecordRepository.create();
      final createdPlanRecord = (await repo.createWorkoutPlanRecord(
        WorkoutPlanRecordInput(workoutPlanId: planId),
      )).value;
      final planResult = await WorkoutPlanRepository.create().getWorkoutPlan(
        planId,
      );
      final planDto = planResult.value;
      final day1Workout = planDto.weeks!.first.days[0].planWorkouts!.first;
      final day2Workout = planDto.weeks!.first.days[1].planWorkouts!.first;

      // Start Day 1 workout so it is inProgress before skipping.
      final inProgressWorkoutRecordId = await db.insert(
        WorkoutRecord.table,
        WorkoutRecord.create(
          version: 1,
          workoutId: workoutId,
          startedAt: 1700000000,
          status: ProgressStatus.inProgress,
        ).toMap(),
      );
      final beforeWeekSkip = (await repo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: createdPlanRecord.id,
          week: 1,
          weekDay: 1,
          workoutPosition: 1,
          workoutRecordId: inProgressWorkoutRecordId,
          status: ProgressStatus.inProgress,
        ),
      )).value;
      final afterWeekSkip = (await repo.skipPlanWeek(
        workoutPlanRecordId: createdPlanRecord.id,
        week: 1,
        workoutsByDay: {
          1: [day1Workout],
          2: [day2Workout],
        },
        existingRecordsByDay: {
          1: beforeWeekSkip.weeks.first.days.first.workouts,
        },
      )).value!;
      expect(afterWeekSkip.status, ProgressStatus.skipped);

      final undoSlots = UndoSkipPlanSlotInput.diffSkippedSlots(
        before: beforeWeekSkip,
        after: afterWeekSkip,
        week: 1,
      );
      expect(undoSlots, hasLength(2));

      final reverted = (await repo.undoSkipPlanSlots(
        workoutPlanRecordId: createdPlanRecord.id,
        week: 1,
        slots: undoSlots,
      )).value;

      expect(reverted.status, ProgressStatus.inProgress);
      // Day 1 restored to inProgress without deleting its WorkoutRecord.
      final day1After = reverted.weeks.first.days
          .firstWhere((d) => d.day == 1)
          .workouts
          .single;
      expect(day1After.status, ProgressStatus.inProgress);
      expect(day1After.workoutRecordId, inProgressWorkoutRecordId);
      // Day 2 synthetic skipped record was deleted cleanly.
      final day2After = reverted.weeks.first.days
          .where((d) => d.day == 2)
          .expand((d) => d.workouts)
          .toList();
      expect(day2After, isEmpty);
      final remainingWorkoutRecords = await db.query(WorkoutRecord.table);
      expect(remainingWorkoutRecords, hasLength(1));
      expect(
        remainingWorkoutRecords.single['status'],
        ProgressStatus.inProgress.value,
      );
    });
  });

  group('active plan redesign widgets', () {
    testWidgets(
      'ActivePlanProgressSummary shows compact metrics and toggles collapsible notes',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: ActivePlanProgressSummary(
                planName: 'Hypertrophy Block',
                description: 'Focus on controlled eccentrics.',
                completedWorkouts: 4,
                totalWorkouts: 12,
                progressPercentage: 33.3,
                completedWeeks: 1,
                totalWeeks: 4,
              ),
            ),
          ),
        );

        expect(find.text('Hypertrophy Block'), findsOneWidget);
        expect(find.text('33%'), findsOneWidget);
        expect(find.text('4/12 workouts'), findsOneWidget);
        expect(find.text('Weeks 1/4'), findsOneWidget);
        expect(find.byType(AppLinearProgressBar), findsOneWidget);
        expect(find.text('Notes'), findsOneWidget);
        expect(find.text('Focus on controlled eccentrics.'), findsNothing);

        await tester.tap(find.text('Notes'));
        await tester.pump();
        expect(find.text('Focus on controlled eccentrics.'), findsOneWidget);
      },
    );

    testWidgets(
      'ActivePlanScheduleHeader hides 1-week strip and jumps back to Today',
      (tester) async {
        const workout = WorkoutDto(
          id: 10,
          name: 'Push Day',
          version: 1,
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.beginner,
          isFavorite: false,
          totalSets: 3,
          totalReps: 24,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        );
        const day1 = WorkoutPlanDayDto(
          id: 1,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
          isRestDay: false,
          planWorkouts: [
            WorkoutPlanWorkoutDto(
              id: 100,
              planVersion: 1,
              position: 1,
              workoutId: 10,
              workout: workout,
            ),
          ],
        );
        const day2 = WorkoutPlanDayDto(
          id: 2,
          planVersion: 1,
          day: 2,
          totalWorkouts: 0,
          isRestDay: true,
        );
        const oneWeekBlock = WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          phase: WorkoutPhase.hypertrophy,
          totalDays: 2,
          totalWorkouts: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [day1, day2],
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActiveWorkoutPlanScheduleCard(
                  weeks: [oneWeekBlock],
                  currentWeekNum: 1,
                  relativeDayIndex: 1,
                  workoutPlanRecord: null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1-week block hides WorkoutPlanWeeksStrip
        expect(find.byType(WorkoutPlanWeeksStrip), findsNothing);
        expect(
          find.byKey(const ValueKey('active-plan-jump-today')),
          findsNothing,
        );
        expect(find.text('Push Day'), findsOneWidget);

        // Select Day 2 -> Today jump pill appears and returns to Day 1
        await tester.tap(find.text('D2'));
        await tester.pumpAndSettle();
        expect(find.text('Rest Day'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('active-plan-jump-today')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('active-plan-jump-today')));
        await tester.pumpAndSettle();
        expect(find.text('Push Day'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('active-plan-jump-today')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'ActivePlanAppBarMenu confirms Skip Week and triggers Undo via snackbar',
      (tester) async {
        const workout = WorkoutDto(
          id: 10,
          name: 'Bench Day',
          version: 1,
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          difficulty: Difficulty.beginner,
          isFavorite: false,
          totalSets: 3,
          totalReps: 24,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        );
        const planDto = WorkoutPlanDto(
          id: 1,
          name: 'Undo Plan',
          currentVersion: 1,
          totalWeeks: 1,
          totalDays: 1,
          totalWorkouts: 1,
          difficulty: Difficulty.beginner,
          isFavorite: false,
          createdBy: CreatedBy.user,
          weeks: [
            WorkoutPlanWeekDto(
              id: 1,
              planVersion: 1,
              startWeek: 1,
              endWeek: 1,
              phase: WorkoutPhase.endurance,
              totalDays: 1,
              totalWorkouts: 1,
              scheduleMode: WorkoutPlanWeekScheduleMode.manual,
              days: [
                WorkoutPlanDayDto(
                  id: 1,
                  planVersion: 1,
                  day: 1,
                  totalWorkouts: 1,
                  isRestDay: false,
                  planWorkouts: [
                    WorkoutPlanWorkoutDto(
                      id: 10,
                      planVersion: 1,
                      position: 1,
                      workoutId: 10,
                      workout: workout,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final now = DateTime.now();
        final initialRecord = WorkoutPlanRecordDto(
          id: 50,
          workoutPlanId: 1,
          workoutPlanVersion: 1,
          status: ProgressStatus.inProgress,
          currentWeek: 1,
          currentDay: 1,
          currentWorkoutPosition: 1,
          startedAt: now,
          weeks: const [],
        );
        final skippedRecord = WorkoutPlanRecordDto(
          id: 50,
          workoutPlanId: 1,
          workoutPlanVersion: 1,
          status: ProgressStatus.skipped,
          currentWeek: 1,
          currentDay: 1,
          currentWorkoutPosition: 1,
          startedAt: now,
          weeks: [
            WorkoutPlanWeekRecordDto(
              id: 100,
              workoutPlanRecordId: 50,
              workoutPlanWeekId: 1,
              week: 1,
              status: ProgressStatus.skipped,
              days: [
                WorkoutPlanDayRecordDto(
                  id: 200,
                  workoutPlanRecordId: 50,
                  workoutPlanWeekRecordId: 100,
                  workoutPlanDayId: 1,
                  week: 1,
                  day: 1,
                  currentWorkoutPosition: 1,
                  status: ProgressStatus.skipped,
                  workouts: [
                    WorkoutPlanWorkoutRecordDto(
                      id: 300,
                      workoutPlanRecordId: 50,
                      workoutPlanWeekRecordId: 100,
                      workoutPlanDayRecordId: 200,
                      workoutPlanWorkoutId: 10,
                      workoutRecordId: 99,
                      position: 1,
                      startedAt: now,
                      status: ProgressStatus.skipped,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final cubit =
            _UndoTrackingPlanRecordCubit(
                workoutPlanRecordRepository:
                    WorkoutPlanRecordRepository.create(),
                workoutPlanRepository: WorkoutPlanRepository.create(),
                workoutRecordRepository: WorkoutRecordRepository.create(),
              )
              ..initialRecordToRestore = initialRecord
              ..skippedRecordToEmit = skippedRecord;
        addTearDown(cubit.close);

        final currentState = CurrentWorkoutPlanRecordState(
          workoutPlan: planDto,
          currentPlanRecord: initialRecord,
          completedWorkouts: 0,
          totalWorkouts: 1,
          currentWeek: 1,
          currentDay: 1,
          workoutIndex: 0,
          todaysWorkouts: const [],
        );
        cubit.seedState(
          WorkoutPlanRecordState.initial().copyWith(
            hasLoadedActivePlan: true,
            currentPlanRecord: currentState,
          ),
        );

        await tester.pumpWidget(
          BlocProvider<WorkoutPlanRecordCubit>.value(
            value: cubit,
            child: MaterialApp(
              home: BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
                builder: (context, state) => AppScaffold(
                  title: 'Undo Plan',
                  actions: [
                    ActivePlanAppBarMenu(
                      state: state.currentPlanRecord,
                      isLoading: state.isLoading,
                      onDelete: () {},
                    ),
                  ],
                  body: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byTooltip('Plan actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('active-plan-skip-week')));
        await tester.pumpAndSettle();
        expect(find.byType(AppConfirmationDialog), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(AppConfirmationDialog),
            matching: find.text('SKIP WEEK'),
          ),
        );
        await tester.pumpAndSettle();

        expect(cubit.skipWeekCalls, 1);
        expect(find.text('Skipped Week 1'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);
        expect(
          cubit.state.currentPlanRecord.currentPlanRecord?.status,
          ProgressStatus.skipped,
        );

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        expect(cubit.undoCalls, 1);
        expect(cubit.lastUndoSlots, hasLength(1));
        expect(cubit.lastUndoSlots.single.wasNewlyCreated, isTrue);
        expect(
          cubit.state.currentPlanRecord.currentPlanRecord?.status,
          ProgressStatus.inProgress,
        );
      },
    );
  });

  testWidgets(
    'ActivePlanProgressSummary Notes toggle meets minimum 48dp height',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ActivePlanProgressSummary(
              planName: 'Test Plan',
              description: 'Keep elbows tucked.',
              completedWorkouts: 1,
              totalWorkouts: 4,
              progressPercentage: 25,
              completedWeeks: 0,
              totalWeeks: 2,
            ),
          ),
        ),
      );
      await tester.pump();

      final notesToggle = find.ancestor(
        of: find.text('Notes'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(notesToggle).height, greaterThanOrEqualTo(48.0));
    },
  );

  group('undoSkipPlanSlots during in-flight operations', () {
    final testDatabase = TestDatabase();

    setUpAll(() async {
      await testDatabase.initialize();
    });

    tearDown(() async {
      await testDatabase.clearWorkoutPlanTables();
      await testDatabase.clearWorkoutTables();
    });

    tearDownAll(() async {
      await testDatabase.destroy();
    });

    Future<
      ({
        WorkoutPlanRecordDto skippedRecord,
        List<UndoSkipPlanSlotInput> undoSlots,
        _TestablePlanRecordCubit cubit,
      })
    >
    seedSkippedPlanRecord() async {
      final db = await testDatabase.db;
      final workoutId = await db.insert(
        Workout.table,
        Workout.create(
          name: 'Undo Queue Workout',
          difficulty: Difficulty.beginner,
        ).toMap(),
      );
      final planId = await db.insert(
        WorkoutPlan.table,
        WorkoutPlan.create(
          name: 'Undo Queue Plan',
          difficulty: Difficulty.beginner,
          totalWeeks: 1,
          totalWorkouts: 1,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      final weekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: planId,
          planVersion: 1,
          phase: WorkoutPhase.hypertrophy,
          startWeek: 1,
          endWeek: 1,
          totalDays: 1,
          totalWorkouts: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        ).toMap(),
      );
      final day1Id = await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
          isRestDay: false,
        ).toMap(),
      );
      await db.insert(
        WorkoutPlanWorkout.table,
        WorkoutPlanWorkout.create(
          workoutPlanId: planId,
          workoutPlanWeekId: weekId,
          workoutPlanDayId: day1Id,
          planVersion: 1,
          position: 1,
          workoutId: workoutId,
        ).toMap(),
      );

      final repo = WorkoutPlanRecordRepository.create();
      final planRepo = WorkoutPlanRepository.create();
      final createdPlanRecord = (await repo.createWorkoutPlanRecord(
        WorkoutPlanRecordInput(workoutPlanId: planId),
      )).value;
      final planDto = (await planRepo.getWorkoutPlan(planId)).value;
      final afterSkip = (await repo.skipPlanWorkout(
        workoutPlanRecordId: createdPlanRecord.id,
        week: 1,
        day: 1,
        workoutPosition: 1,
        workoutId: workoutId,
      )).value;
      final undoSlots = UndoSkipPlanSlotInput.diffSkippedSlots(
        before: createdPlanRecord,
        after: afterSkip,
        week: 1,
      );

      final cubit = _TestablePlanRecordCubit(
        workoutPlanRecordRepository: repo,
        workoutPlanRepository: planRepo,
      );
      cubit.seedState(
        WorkoutPlanRecordState.initial().copyWith(
          hasLoadedActivePlan: true,
          currentPlanRecord: CurrentWorkoutPlanRecordState(
            workoutPlan: planDto,
            currentPlanRecord: afterSkip,
            completedWorkouts: 0,
            totalWorkouts: 1,
            currentWeek: 1,
            currentDay: 1,
            workoutIndex: 0,
            todaysWorkouts: const [],
          ),
        ),
      );
      return (skippedRecord: afterSkip, undoSlots: undoSlots, cubit: cubit);
    }

    testWidgets(
      'queues undo behind in-flight loading state and restores skipped slot',
      (tester) async {
        final seeded = (await tester.runAsync(seedSkippedPlanRecord))!;
        final cubit = seeded.cubit;
        addTearDown(cubit.close);

        // Simulate an in-flight operation.
        cubit.seedState(cubit.state.copyWith(isLoading: true));

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Show Undo',
                  onPressed: () {
                    showUndoSkipSnackBar(
                      context,
                      cubit: cubit,
                      message: 'Skipped workout',
                      planRecordId: seeded.skippedRecord.id,
                      week: 1,
                      slots: seeded.undoSlots,
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('SHOW UNDO'));
        await tester.pumpAndSettle();

        // Tap Undo while cubit is still busy — must remain queued, not applied yet.
        await tester.tap(find.text('Undo'));
        await tester.pump();
        expect(
          cubit.state.currentPlanRecord.currentPlanRecord?.status,
          ProgressStatus.skipped,
        );

        // Release the in-flight operation; Undo should execute automatically.
        cubit.seedState(cubit.state.copyWith(isLoading: false));
        for (var i = 0; i < 40; i++) {
          if (cubit.state.currentPlanRecord.currentPlanRecord?.status ==
                  ProgressStatus.inProgress &&
              !cubit.state.isLoading) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }

        expect(
          cubit.state.currentPlanRecord.currentPlanRecord?.status,
          ProgressStatus.inProgress,
        );
        expect(cubit.state.error, isNull);
        expect(
          find.text(
            'Could not undo skip because this plan is no longer active.',
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'surfaces explicit error snackbar when plan is deleted during in-flight operation',
      (tester) async {
        final seeded = (await tester.runAsync(seedSkippedPlanRecord))!;
        final cubit = seeded.cubit;
        addTearDown(cubit.close);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Show Undo',
                  onPressed: () {
                    showUndoSkipSnackBar(
                      context,
                      cubit: cubit,
                      message: 'Skipped workout',
                      planRecordId: seeded.skippedRecord.id,
                      week: 1,
                      slots: seeded.undoSlots,
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('SHOW UNDO'));
        await tester.pumpAndSettle();

        // Start deletion and tap Undo while deletion is in flight.
        final deleteFuture = cubit.deleteWorkoutPlanRecord(
          seeded.skippedRecord.id,
        );
        await tester.tap(find.text('Undo'));
        await tester.pump();
        final expectedError = find.text(
          'Could not undo skip because this plan is no longer active.',
        );
        var deleteDone = false;
        deleteFuture.whenComplete(() => deleteDone = true);
        for (var i = 0; i < 80; i++) {
          if (deleteDone && expectedError.evaluate().isNotEmpty) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }

        expect(deleteDone, isTrue);
        for (var i = 0; i < 20; i++) {
          if (expectedError.evaluate().isNotEmpty) break;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(
          cubit.state.error?.description,
          'Could not undo skip because this plan is no longer active.',
        );
        expect(expectedError, findsOneWidget);
      },
    );

    testWidgets(
      'ActiveWorkoutPlanContent still shows Undo snackbar after Skip Workout toggles AppSkeleton',
      (tester) async {
        final seeded = (await tester.runAsync(seedSkippedPlanRecord))!;
        final cubit = seeded.cubit;
        addTearDown(cubit.close);

        // Start from the unskipped record so Skip Workout runs through AppSkeleton.
        await tester.runAsync(() async {
          await cubit.undoSkipPlanSlots(
            workoutPlanRecordId: seeded.skippedRecord.id,
            week: 1,
            slots: seeded.undoSlots,
          );
        });

        await tester.pumpWidget(
          BlocProvider<WorkoutPlanRecordCubit>.value(
            value: cubit,
            child: MaterialApp(
              home: Scaffold(
                body:
                    BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
                      builder: (context, state) => ActiveWorkoutPlanContent(
                        state: state.currentPlanRecord,
                        isLoading: state.isLoading,
                      ),
                    ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final actions = find.byKey(
          const ValueKey('active-plan-workout-actions-1'),
        );
        await tester.ensureVisible(actions);
        await tester.tap(actions);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Skip Workout').last);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AppConfirmationDialog),
            matching: find.widgetWithText(AppTextButton, 'SKIP WORKOUT'),
          ),
        );

        final undoFinder = find.text('Undo');
        for (var i = 0; i < 40; i++) {
          if (undoFinder.evaluate().isNotEmpty) break;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }

        expect(undoFinder, findsOneWidget);
      },
    );
  });
}

class _TestablePlanRecordCubit extends WorkoutPlanRecordCubit {
  _TestablePlanRecordCubit({
    required super.workoutPlanRecordRepository,
    required super.workoutPlanRepository,
  });

  void seedState(WorkoutPlanRecordState next) => emit(next);
}
