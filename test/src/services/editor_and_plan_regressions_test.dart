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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/undo_skip_plan_slot_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/workout_plan_draft_metadata.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/workout_draft_metadata.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_workout_draft.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

void main() {
  final testDatabase = TestDatabase();
  late WorkoutRepository workoutRepository;
  late WorkoutRecordRepository workoutRecordRepository;
  late WorkoutPlanRecordRepository planRecordRepository;

  setUpAll(() async {
    await testDatabase.initialize();
    workoutRepository = WorkoutRepository.create();
    workoutRecordRepository = WorkoutRecordRepository.create();
    planRecordRepository = WorkoutPlanRecordRepository.create();
  });

  setUp(() async {
    await testDatabase.clearWorkoutPlanTables();
    await testDatabase.clearWorkoutTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  group('Phase 2 SQLite index query plans', () {
    test('uses indexes for options and plan week/day record lookups', () async {
      final db = await testDatabase.db;
      final queries = <({String sql, List<Object?> args, String indexName})>[
        (
          sql:
              'EXPLAIN QUERY PLAN SELECT * FROM ${WorkoutSetExerciseOption.table} '
              'WHERE ${WorkoutSetExerciseOptionColumns.workoutSetId.equal}',
          args: const [1],
          indexName: 'idx_exercise_option_workout_set_id',
        ),
        (
          sql:
              'EXPLAIN QUERY PLAN SELECT * FROM ${WorkoutPlanWeekRecord.table} '
              'WHERE ${WorkoutPlanWeekRecordColumns.workoutPlanRecordId.equal} '
              'AND ${WorkoutPlanWeekRecordColumns.week.equal}',
          args: const [1, 1],
          indexName: 'idx_workout_plan_week_records_record_week',
        ),
        (
          sql:
              'EXPLAIN QUERY PLAN SELECT * FROM ${WorkoutPlanDayRecord.table} '
              'WHERE ${WorkoutPlanDayRecordColumns.workoutPlanWeekRecordId.equal} '
              'AND ${WorkoutPlanDayRecordColumns.day.equal}',
          args: const [1, 1],
          indexName: 'idx_workout_plan_day_records_week_day',
        ),
      ];

      for (final query in queries) {
        final plan = await db.rawQuery(query.sql, query.args);
        final details = plan.map((row) => row['detail'].toString()).join(' | ');
        expect(
          details,
          contains(query.indexName),
          reason: 'Expected ${query.indexName} in query plan: $details',
        );
      }
    });
  });

  group('ActiveWorkoutDraft and editor metadata helpers', () {
    test(
      'ActiveWorkoutDraft round-trips rest origin and rejects corrupt payloads',
      () {
        const draft = ActiveWorkoutDraft(
          setPosition: 1,
          setNumber: 2,
          exercisePosition: 0,
          isResting: true,
          restOriginSetPosition: 1,
          restOriginSetNumber: 1,
          restOriginExercisePosition: 1,
          restAdjustmentSecs: 30,
          selectedExerciseId: 42,
        );

        final decoded = ActiveWorkoutDraft.tryDecode(draft.encode());
        expect(decoded, isNotNull);
        expect(decoded!.restOriginSetPosition, 1);
        expect(decoded.restOriginSetNumber, 1);
        expect(decoded.restOriginExercisePosition, 1);
        expect(decoded.restAdjustmentSecs, 30);
        expect(decoded.selectedExerciseId, 42);

        expect(ActiveWorkoutDraft.tryDecode('{bad json'), isNull);
        expect(
          ActiveWorkoutDraft.tryDecode(
            '{"setPosition":"1","setNumber":1,"exercisePosition":0}',
          ),
          isNull,
        );
      },
    );

    test('WorkoutDraftMetadata round-trips and rejects unknown enums', () {
      const input = WorkoutInput(
        name: 'Push Day',
        difficulty: Difficulty.intermediate,
        isFavorite: true,
        editorType: EditorType.basic,
        description: Nullable('  Heavy press  '),
      );
      final encoded = workoutInputToDraftMetadata(input)!;
      final parsed = tryWorkoutInputFromDraftMetadata(encoded);
      expect(parsed, isNotNull);
      expect(parsed!.name, 'Push Day');
      expect(parsed.description.value, 'Heavy press');
      expect(parsed.isFavorite, isTrue);

      expect(
        tryWorkoutInputFromDraftMetadata({
          ...encoded,
          'difficulty': 'mythical',
        }),
        isNull,
      );
      expect(
        tryWorkoutInputFromDraftMetadata({...encoded, 'description': '   '})!
            .description
            .value,
        isNull,
      );
    });

    test('WorkoutPlanDraftMetadata round-trips and rejects unknown enums', () {
      const input = WorkoutPlanInput(
        name: 'Strength Block',
        difficulty: Difficulty.advanced,
        isFavorite: false,
        scheduleType: WorkoutPlanScheduleType.fixed,
        description: Nullable('  4-week cycle  '),
      );
      final encoded = planInputToDraftMetadata(input, advanced: true)!;
      final parsed = tryPlanInputFromDraftMetadata(encoded);
      expect(parsed, isNotNull);
      expect(parsed!.name, 'Strength Block');
      expect(parsed.description.value, '4-week cycle');
      expect(tryPlanAdvancedFromDraftMetadata(encoded), isTrue);

      expect(
        tryPlanInputFromDraftMetadata({
          ...encoded,
          'scheduleType': 'unknown_mode',
        }),
        isNull,
      );
    });
  });

  group('Repository regression guards', () {
    test('batchUpsertWorkoutSets rejects duplicate set IDs', () async {
      final db = await testDatabase.db;
      final workoutId = await createTestWorkout(db, name: 'Dup Set Check');
      final result = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: const [
          WorkoutSetUpsertInput(
            id: 999,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 60,
            position: 1,
            exercises: [],
          ),
          WorkoutSetUpsertInput(
            id: 999,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 60,
            position: 2,
            exercises: [],
          ),
        ],
      );
      expect(result.isErr(), isTrue);
      expect(result.error.type, SingleErrorTypes.invalidInput);
    });

    test('updateWorkoutSetRestSecs and updateCardioSetRestSecs persist on target rows', () async {
      final db = await testDatabase.db;
      final now = DateUtilities.getNowUtcUnix();
      final workoutId = await createTestWorkout(db, name: 'Rest Persist');
      final workoutRecordId = await createTestWorkoutRecord(
        db,
        workoutId: workoutId,
        version: 1,
        startedAt: now,
      );
      final strengthSetId = await db.insert(
        WorkoutSet.table,
        WorkoutSet.create(
          position: 1,
          workoutId: workoutId,
          workoutVersion: 1,
          setType: WorkoutSetType.standard,
          minSets: 1,
          recommendedRestSecs: 60,
          totalExercises: 1,
        ).toMap(),
      );
      final strengthSetRecordId = await db.insert(
        WorkoutSetRecord.table,
        WorkoutSetRecord.create(
          workoutSetId: strengthSetId,
          workoutRecordId: workoutRecordId,
          setNumber: 1,
          startedAt: now,
          totalRestSecs: 0,
        ).toMap(),
      );

      final strengthRes = await workoutRecordRepository
          .updateWorkoutSetRestSecs(
            workoutRecordId: workoutRecordId,
            workoutSetId: strengthSetId,
            setNumber: 1,
            restSecs: 95,
          );
      expect(strengthRes.isOk(), isTrue);
      final updatedStrengthSet = (await db.query(
        WorkoutSetRecord.table,
        where: WorkoutSetRecordColumns.id.equal,
        whereArgs: [strengthSetRecordId],
      )).single;
      expect(
        updatedStrengthSet[WorkoutSetRecordColumns.totalRestSecs.value],
        95,
      );

      final cardioExerciseId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Row',
          type: ExerciseType.cardio,
          difficulty: Difficulty.beginner,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
      );
      final cardioSetId = await db.insert(
        WorkoutCardioSet.table,
        WorkoutCardioSet.create(
          workoutId: workoutId,
          workoutVersion: 1,
          position: 1,
          setType: CardioSetType.constant,
          rounds: 2,
          restSecs: 30,
        ).toMap(),
      );
      final cardioSetExId = await db.insert(
        WorkoutCardioSetExercise.table,
        WorkoutCardioSetExercise.create(
          workoutId: workoutId,
          workoutVersion: 1,
          workoutCardioSetId: cardioSetId,
          exerciseId: cardioExerciseId,
          position: 1,
          mode: CardioBaseMode.time,
          quantity: 60,
          restSecs: 10,
        ).toMap(),
      );
      final cardioSetRecordId = await db.insert(
        WorkoutCardioSetRecord.table,
        WorkoutCardioSetRecord.create(
          workoutRecordId: workoutRecordId,
          workoutCardioSetId: cardioSetId,
          roundNumber: 1,
          startedAt: now,
          totalRestSecs: 0,
        ).toMap(),
      );
      final cardioExRecordId = await db.insert(
        WorkoutCardioSetExerciseRecord.table,
        WorkoutCardioSetExerciseRecord.create(
          workoutCardioSetExerciseId: cardioSetExId,
          workoutRecordId: workoutRecordId,
          workoutCardioSetRecordId: cardioSetRecordId,
          exerciseId: cardioExerciseId,
          position: 1,
          mode: CardioBaseMode.time,
          quantity: 60,
          durationSecs: 60,
          restSecs: 0,
          rpe: 7,
        ).toMap(),
      );

      final cardioRoundRes = await workoutRecordRepository
          .updateCardioSetRestSecs(
            workoutRecordId: workoutRecordId,
            workoutCardioSetId: cardioSetId,
            roundNumber: 1,
            exercisePosition: 1,
            restSecs: 45,
            isRoundRest: true,
          );
      expect(cardioRoundRes.isOk(), isTrue);
      final updatedCardioSet = (await db.query(
        WorkoutCardioSetRecord.table,
        where: WorkoutCardioSetRecordColumns.id.equal,
        whereArgs: [cardioSetRecordId],
      )).single;
      expect(
        updatedCardioSet[WorkoutCardioSetRecordColumns.totalRestSecs.value],
        45,
      );

      final cardioExRes = await workoutRecordRepository.updateCardioSetRestSecs(
        workoutRecordId: workoutRecordId,
        workoutCardioSetId: cardioSetId,
        roundNumber: 1,
        exercisePosition: 1,
        restSecs: 20,
        isRoundRest: false,
      );
      expect(cardioExRes.isOk(), isTrue);
      final updatedCardioEx = (await db.query(
        WorkoutCardioSetExerciseRecord.table,
        where: WorkoutCardioSetExerciseRecordColumns.id.equal,
        whereArgs: [cardioExRecordId],
      )).single;
      expect(
        updatedCardioEx[WorkoutCardioSetExerciseRecordColumns.restSecs.value],
        20,
      );
    });

    test('undoSkipPlanSlots rejects abandoned plan and preserves droppedAt on restored abandoned workout', () async {
      final db = await testDatabase.db;
      final now = DateUtilities.getNowUtcUnix();
      final droppedAt = now - 3600;
      final workoutId = await createTestWorkout(db, name: 'Undo Workout');
      final planId = await db.insert(
        WorkoutPlan.table,
        WorkoutPlan.create(
          name: 'Undo Safety Plan',
          totalWeeks: 1,
          totalDays: 1,
          totalWorkouts: 1,
          difficulty: Difficulty.beginner,
        ).toMap(),
      );
      final planWeekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: planId,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          totalDays: 1,
          totalWorkouts: 1,
        ).toMap(),
      );
      final planDayId = await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: planId,
          workoutPlanWeekId: planWeekId,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
        ).toMap(),
      );
      final planWorkoutId = await db.insert(
        WorkoutPlanWorkout.table,
        WorkoutPlanWorkout.create(
          position: 1,
          workoutPlanId: planId,
          workoutPlanWeekId: planWeekId,
          workoutPlanDayId: planDayId,
          planVersion: 1,
          workoutId: workoutId,
        ).toMap(),
      );

      final abandonedPlanRecordId = await db.insert(
        WorkoutPlanRecord.table,
        WorkoutPlanRecord.create(
          planId,
          startedAt: now,
          status: ProgressStatus.abandoned,
        ).toMap(),
      );

      final abandonedRes = await planRecordRepository.undoSkipPlanSlots(
        workoutPlanRecordId: abandonedPlanRecordId,
        week: 1,
        slots: const [],
      );
      expect(abandonedRes.isErr(), isTrue);
      expect(abandonedRes.error.type, SingleErrorTypes.invalidInput);

      final activePlanRecordId = await db.insert(
        WorkoutPlanRecord.table,
        WorkoutPlanRecord.create(
          planId,
          startedAt: now,
          status: ProgressStatus.inProgress,
        ).toMap(),
      );
      final weekRecordId = await db.insert(
        WorkoutPlanWeekRecord.table,
        WorkoutPlanWeekRecord.create(
          workoutPlanRecordId: activePlanRecordId,
          workoutPlanWeekId: planWeekId,
          week: 1,
          status: ProgressStatus.skipped,
        ).toMap(),
      );
      final dayRecordId = await db.insert(
        WorkoutPlanDayRecord.table,
        WorkoutPlanDayRecord.create(
          workoutPlanRecordId: activePlanRecordId,
          workoutPlanWeekRecordId: weekRecordId,
          workoutPlanDayId: planDayId,
          day: 1,
          week: 1,
          status: ProgressStatus.skipped,
        ).toMap(),
      );
      final workoutRecordId = await db.insert(
        WorkoutRecord.table,
        WorkoutRecord.create(
          workoutId: workoutId,
          version: 1,
          startedAt: now - 7200,
          droppedAt: droppedAt,
          status: ProgressStatus.skipped,
          totalSets: 0,
          totalReps: 0,
          totalRestSecs: 0,
          totalVolume: 0,
          muscleGroups: const {},
        ).toMap(),
      );
      final planWorkoutRecordId = await db.insert(
        WorkoutPlanWorkoutRecord.table,
        WorkoutPlanWorkoutRecord.create(
          workoutPlanRecordId: activePlanRecordId,
          workoutPlanWeekRecordId: weekRecordId,
          workoutPlanDayRecordId: dayRecordId,
          workoutPlanWorkoutId: planWorkoutId,
          workoutRecordId: workoutRecordId,
          position: 1,
          status: ProgressStatus.skipped,
        ).toMap(),
      );

      Future<Map<String, Object?>> queryById(
        String table,
        String idCol,
        int id,
      ) async => (await db.query(table, where: idCol, whereArgs: [id])).single;
      UndoSkipPlanSlotInput undoSlot(int workoutRecordId) =>
          UndoSkipPlanSlotInput(
            week: 1,
            day: 1,
            workoutPosition: 1,
            planWorkoutRecordId: planWorkoutRecordId,
            workoutRecordId: workoutRecordId,
            wasNewlyCreated: false,
            previousStatus: ProgressStatus.abandoned,
          );
      // Mismatched ownership ID should be ignored.
      await planRecordRepository.undoSkipPlanSlots(
        workoutPlanRecordId: activePlanRecordId,
        week: 1,
        slots: [undoSlot(workoutRecordId + 999)],
      );
      final stillSkipped = await queryById(
        WorkoutRecord.table,
        WorkoutRecordColumns.id.equal,
        workoutRecordId,
      );
      expect(
        stillSkipped[WorkoutRecordColumns.status.value],
        ProgressStatus.skipped.value,
      );
      // Matching slot restores abandoned status and preserves droppedAt.
      await planRecordRepository.undoSkipPlanSlots(
        workoutPlanRecordId: activePlanRecordId,
        week: 1,
        slots: [undoSlot(workoutRecordId)],
      );
      final restored = await queryById(
        WorkoutRecord.table,
        WorkoutRecordColumns.id.equal,
        workoutRecordId,
      );
      expect(
        restored[WorkoutRecordColumns.status.value],
        ProgressStatus.abandoned.value,
      );
      expect(restored[WorkoutRecordColumns.droppedAt.value], droppedAt);
    });

    test(
      'createWorkoutPlanVersionWithWeeks rejects plans not starting at week 1',
      () async {
        final planRepo = WorkoutPlanRepository.create();
        final result = await planRepo.createWorkoutPlanVersionWithWeeks(
          workoutPlanId: 0,
          creation: const WorkoutPlanInput(
            name: 'Week 2 Start Plan',
            difficulty: Difficulty.beginner,
          ),
          weeks: const [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 2,
              endWeek: 2,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  isRestDay: true,
                  workouts: [],
                ),
              ],
            ),
          ],
        );

        expect(result.isErr(), isTrue);
        expect(result.error.description, 'Week blocks must start at Week 1');
      },
    );

    test(
      'skipPlanWorkout refuses to overwrite a completed WorkoutRecord',
      () async {
        final db = await testDatabase.db;
        final now = DateUtilities.getNowUtcUnix();
        final workoutId = await createTestWorkout(
          db,
          name: 'Completed Guard Workout',
        );
        final planId = await db.insert(
          WorkoutPlan.table,
          WorkoutPlan.create(
            name: 'Completed Guard Plan',
            difficulty: Difficulty.beginner,
            totalWeeks: 1,
            totalDays: 1,
            totalWorkouts: 1,
          ).toMap(),
        );
        final planWeekId = await db.insert(
          WorkoutPlanWeek.table,
          WorkoutPlanWeek.create(
            workoutPlanId: planId,
            planVersion: 1,
            startWeek: 1,
            endWeek: 1,
            totalDays: 1,
            totalWorkouts: 1,
          ).toMap(),
        );
        final planDayId = await db.insert(
          WorkoutPlanDay.table,
          WorkoutPlanDay.create(
            workoutPlanId: planId,
            workoutPlanWeekId: planWeekId,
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
            workoutPlanWeekId: planWeekId,
            workoutPlanDayId: planDayId,
            planVersion: 1,
            workoutId: workoutId,
            position: 1,
            isOptional: false,
          ).toMap(),
        );
        final planRecordId = await db.insert(
          WorkoutPlanRecord.table,
          WorkoutPlanRecord.create(
            planId,
            startedAt: now - 3600,
            status: ProgressStatus.inProgress,
          ).toMap(),
        );
        final workoutRecordId = await db.insert(
          WorkoutRecord.table,
          WorkoutRecord.create(
            workoutId: workoutId,
            version: 1,
            startedAt: now - 1800,
            completedAt: now - 600,
            status: ProgressStatus.completed,
            totalSets: 1,
            totalReps: 10,
            totalRestSecs: 60,
            totalVolume: 0,
            muscleGroups: const {},
          ).toMap(),
        );

        final result = await planRecordRepository.skipPlanWorkout(
          workoutPlanRecordId: planRecordId,
          week: 1,
          day: 1,
          workoutPosition: 1,
          workoutId: workoutId,
          existingWorkoutRecordId: workoutRecordId,
        );

        expect(result.isErr(), isTrue);
        final row = (await db.query(
          WorkoutRecord.table,
          where: WorkoutRecordColumns.id.equal,
          whereArgs: [workoutRecordId],
        )).single;
        expect(
          row[WorkoutRecordColumns.status.value],
          ProgressStatus.completed.value,
        );

        // Nonexistent existingWorkoutRecordId must return notFound.
        final missingRes = await planRecordRepository.skipPlanWorkout(
          workoutPlanRecordId: planRecordId,
          week: 1,
          day: 1,
          workoutPosition: 1,
          workoutId: workoutId,
          existingWorkoutRecordId: 999999,
        );
        expect(missingRes.isErr(), isTrue);
        expect(missingRes.error.type, SingleErrorTypes.notFound);

        // Completed plan slot must reject skip even when existingWorkoutRecordId is null.
        final weekRecId = await db.insert(
          WorkoutPlanWeekRecord.table,
          WorkoutPlanWeekRecord.create(
            workoutPlanRecordId: planRecordId,
            workoutPlanWeekId: planWeekId,
            week: 1,
            status: ProgressStatus.completed,
          ).toMap(),
        );
        final dayRecId = await db.insert(
          WorkoutPlanDayRecord.table,
          WorkoutPlanDayRecord.create(
            workoutPlanRecordId: planRecordId,
            workoutPlanWeekRecordId: weekRecId,
            workoutPlanDayId: planDayId,
            day: 1,
            week: 1,
            status: ProgressStatus.completed,
          ).toMap(),
        );
        final pwwId =
            (await db.query(
                  WorkoutPlanWorkout.table,
                  where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
                  whereArgs: [planDayId],
                )).single[WorkoutPlanWorkoutColumns.id.value]!
                as int;
        await db.insert(
          WorkoutPlanWorkoutRecord.table,
          WorkoutPlanWorkoutRecord.create(
            workoutPlanRecordId: planRecordId,
            workoutPlanWeekRecordId: weekRecId,
            workoutPlanDayRecordId: dayRecId,
            workoutPlanWorkoutId: pwwId,
            workoutRecordId: workoutRecordId,
            position: 1,
            status: ProgressStatus.completed,
          ).toMap(),
        );
        final nullIdRes = await planRecordRepository.skipPlanWorkout(
          workoutPlanRecordId: planRecordId,
          week: 1,
          day: 1,
          workoutPosition: 1,
          workoutId: workoutId,
        );
        expect(nullIdRes.isErr(), isTrue);
        expect(nullIdRes.error.type, SingleErrorTypes.invalidInput);
      },
    );

    test('batchUpsertWorkoutSets deduplicates/excludes primary alternative options and rejects foreign set id on version bump', () async {
      final db = await testDatabase.db;
      final primaryEx = await createTestStrengthExercise(
        db,
        name: 'Primary Ex',
      );
      final altEx = await createTestStrengthExercise(db, name: 'Alt Ex');

      final createResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: 0,
        creation: const WorkoutInput(
          name: 'Options Guard Workout',
          difficulty: Difficulty.beginner,
          editorType: EditorType.advanced,
        ),
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                exerciseId: primaryEx,
                position: 1,
                minReps: 8,
                maxReps: 10,
                alternativeExerciseIds: [primaryEx, altEx, altEx],
              ),
            ],
          ),
        ],
      );
      expect(createResult.isOk(), isTrue);
      final workoutId = createResult.value;

      final options = await db.query(
        WorkoutSetExerciseOption.table,
        where: WorkoutSetExerciseOptionColumns.workoutId.equal,
        whereArgs: [workoutId],
      );
      expect(options, hasLength(1));
      expect(
        options.single[WorkoutSetExerciseOptionColumns.exerciseId.value],
        altEx,
      );

      // Insert a workout record so subsequent edit triggers updateVersion == true.
      await db.insert(
        WorkoutRecord.table,
        WorkoutRecord.create(
          workoutId: workoutId,
          version: 1,
          startedAt: DateUtilities.getNowUtcUnix() - 600,
          status: ProgressStatus.inProgress,
        ).toMap(),
      );

      final foreignResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            id: 999999,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                exerciseId: primaryEx,
                position: 1,
                minReps: 8,
              ),
            ],
          ),
        ],
      );
      expect(foreignResult.isErr(), isTrue);
      expect(foreignResult.error.type, SingleErrorTypes.invalidInput);
    });

    test(
      'batchUpsertCardioWorkoutSets rejects duplicate cardio set IDs',
      () async {
        final db = await testDatabase.db;
        final cardioExId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Dup Cardio Ex',
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        );
        final created = await workoutRepository.batchUpsertCardioWorkoutSets(
          workoutId: 0,
          creation: const WorkoutInput(
            name: 'Dup Cardio Workout',
            difficulty: Difficulty.beginner,
            editorType: EditorType.cardio,
          ),
          inputs: [
            WorkoutCardioSetUpsertInput(
              setType: CardioSetType.constant,
              rounds: 1,
              restSecs: 30,
              position: 1,
              exercises: [
                WorkoutCardioSetExerciseUpsertInput(
                  exerciseId: cardioExId,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 60,
                  restSecs: 0,
                ),
              ],
            ),
          ],
        );
        expect(created.isOk(), isTrue);
        final cardioSetId = created.value.cardioSets!.single.id;
        final dupInput = WorkoutCardioSetUpsertInput(
          id: cardioSetId,
          setType: CardioSetType.constant,
          rounds: 1,
          restSecs: 30,
          position: 1,
          exercises: [
            WorkoutCardioSetExerciseUpsertInput(
              exerciseId: cardioExId,
              position: 1,
              mode: CardioBaseMode.time,
              quantity: 60,
              restSecs: 0,
            ),
          ],
        );
        final dupResult = await workoutRepository.batchUpsertCardioWorkoutSets(
          workoutId: created.value.id,
          inputs: [dupInput, dupInput],
        );
        expect(dupResult.isErr(), isTrue);
        expect(dupResult.error.type, SingleErrorTypes.invalidInput);
      },
    );
  });
}
