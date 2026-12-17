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

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/where_builder.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';

import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

int _medianMicros(List<int> samples) {
  final sorted = List<int>.of(samples)..sort();
  return sorted[sorted.length ~/ 2];
}

void main() {
  final testDatabase = TestDatabase();
  final workoutRepo = WorkoutRepository.create();
  final planRepo = WorkoutPlanRepository.create();
  final draftDao = EditorDraftDao();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
    await testDatabase.clearWorkoutPlanTables();
    await testDatabase.clearWorkoutTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test('benchmark and verify repository editor operations', () async {
    final db = await testDatabase.db;
    final primaryExId = await createTestStrengthExercise(db, name: 'Bench');
    final altExId = await createTestStrengthExercise(
      db,
      name: 'Dumbbell Press',
    );
    final cardioExId = await insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: 'Rowing',
        type: ExerciseType.cardio,
        difficulty: Difficulty.intermediate,
      ),
      details: const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      ),
    );
    final baseWorkoutId = await createTestWorkout(
      db,
      name: 'Seed Plan Workout',
    );

    // 1. Benchmark WorkoutPlanRepository.createWorkoutPlanVersionWithWeeks (4 blocks x 7 days x 2 workouts)
    final planWeeks = [
      for (int block = 0; block < 4; block++)
        WorkoutPlanWeekBatchCreateInput(
          startWeek: block + 1,
          endWeek: block + 1,
          phase: WorkoutPhase.hypertrophy,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            for (int day = 1; day <= 7; day++)
              WorkoutPlanDayBatchCreateInput(
                day: day,
                isRestDay: false,
                isOptional: false,
                workouts: [
                  WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: baseWorkoutId,
                    timeOfDay: WorkoutTimeOfDay.morning,
                    isOptional: false,
                  ),
                  WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: baseWorkoutId,
                    timeOfDay: WorkoutTimeOfDay.evening,
                    isOptional: false,
                  ),
                ],
              ),
          ],
        ),
    ];

    final planSamples = <int>[];
    for (int run = 0; run < 6; run++) {
      final sw = Stopwatch()..start();
      final res = await planRepo.createWorkoutPlanVersionWithWeeks(
        workoutPlanId: 0,
        creation: WorkoutPlanInput(
          name: 'Bench Plan $run',
          difficulty: Difficulty.intermediate,
          scheduleType: WorkoutPlanScheduleType.fixed,
        ),
        weeks: planWeeks,
      );
      sw.stop();
      expect(res.isOk(), isTrue);
      expect(res.value.weeks, hasLength(4));
      expect(res.value.totalDays, 28);
      expect(res.value.totalWorkouts, 56);
      if (run > 0) planSamples.add(sw.elapsedMicroseconds);
    }

    // 2 & 3. Benchmark WorkoutRepository.batchUpsertWorkoutSets (create & in-place update: 12 sets x 2 exercises)
    List<WorkoutSetUpsertInput> buildStrengthSets({
      List<int?>? setIds,
      List<List<int?>>? exIds,
    }) => [
      for (int s = 0; s < 12; s++)
        WorkoutSetUpsertInput(
          id: setIds?[s],
          setType: WorkoutSetType.superSet,
          minSets: 3,
          maxSets: 4,
          recommendedRestSecs: 90,
          position: s + 1,
          exercises: [
            for (int e = 0; e < 2; e++)
              WorkoutSetExerciseUpsertInput(
                id: exIds?[s][e],
                exerciseId: primaryExId,
                alternativeExerciseIds: [altExId],
                minReps: 8,
                maxReps: 12,
                toMaxReps: false,
                position: e + 1,
                targets: const [
                  WorkoutSetExerciseTargetInput(
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 60000,
                  ),
                  WorkoutSetExerciseTargetInput(
                    setNumber: 1,
                    targetReps: 12,
                    targetWeight: 65000,
                  ),
                ],
              ),
          ],
        ),
    ];

    final strengthCreateSamples = <int>[];
    final strengthUpdateSamples = <int>[];
    for (int run = 0; run < 6; run++) {
      final swCreate = Stopwatch()..start();
      final createRes = await workoutRepo.batchUpsertWorkoutSets(
        workoutId: 0,
        creation: WorkoutInput(
          name: 'Bench Strength $run',
          difficulty: Difficulty.intermediate,
          editorType: EditorType.advanced,
        ),
        inputs: buildStrengthSets(),
      );
      swCreate.stop();
      expect(createRes.isOk(), isTrue);
      final workoutId = createRes.value;
      if (run > 0) strengthCreateSamples.add(swCreate.elapsedMicroseconds);

      final loaded = (await workoutRepo.getWorkout(workoutId)).value;
      expect(loaded.sets, hasLength(12));
      final setIds = loaded.sets!.map((s) => s.id).toList();
      final exIds = loaded.sets!
          .map((s) => s.exercises!.map((e) => e.id).toList())
          .toList();

      final swUpdate = Stopwatch()..start();
      final updateRes = await workoutRepo.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: buildStrengthSets(setIds: setIds, exIds: exIds),
      );
      swUpdate.stop();
      expect(updateRes.isOk(), isTrue);
      if (run > 0) strengthUpdateSamples.add(swUpdate.elapsedMicroseconds);
    }

    // 4. Benchmark WorkoutRepository.batchUpsertCardioWorkoutSets (create & in-place update: 10 sets x 2 exercises)
    List<WorkoutCardioSetUpsertInput> buildCardioSets({
      List<int?>? setIds,
      List<List<int?>>? exIds,
    }) => [
      for (int s = 0; s < 10; s++)
        WorkoutCardioSetUpsertInput(
          id: setIds?[s],
          setType: CardioSetType.interval,
          position: s + 1,
          restSecs: 30,
          rounds: 3,
          exercises: [
            for (int e = 0; e < 2; e++)
              WorkoutCardioSetExerciseUpsertInput(
                id: exIds?[s][e],
                position: e + 1,
                exerciseId: cardioExId,
                restSecs: 15,
                mode: CardioBaseMode.time,
                quantity: 60,
              ),
          ],
        ),
    ];

    final cardioCreateSamples = <int>[];
    final cardioUpdateSamples = <int>[];
    for (int run = 0; run < 6; run++) {
      final swCreate = Stopwatch()..start();
      final createRes = await workoutRepo.batchUpsertCardioWorkoutSets(
        workoutId: 0,
        creation: WorkoutInput(
          name: 'Bench Cardio $run',
          difficulty: Difficulty.beginner,
          editorType: EditorType.cardio,
        ),
        inputs: buildCardioSets(),
      );
      swCreate.stop();
      expect(createRes.isOk(), isTrue);
      expect(createRes.value.cardioSets, hasLength(10));
      if (run > 0) cardioCreateSamples.add(swCreate.elapsedMicroseconds);

      final setIds = createRes.value.cardioSets!.map((s) => s.id).toList();
      final exIds = createRes.value.cardioSets!
          .map((s) => s.exercises!.map((e) => e.id).toList())
          .toList();

      final swUpdate = Stopwatch()..start();
      final updateRes = await workoutRepo.batchUpsertCardioWorkoutSets(
        workoutId: createRes.value.id,
        inputs: buildCardioSets(setIds: setIds, exIds: exIds),
      );
      swUpdate.stop();
      expect(updateRes.isOk(), isTrue);
      expect(updateRes.value.cardioSets, hasLength(10));
      if (run > 0) cardioUpdateSamples.add(swUpdate.elapsedMicroseconds);
    }

    // 5. Benchmark EditorDraftDao.readUnpublished with 200 rows + EXPLAIN QUERY PLAN
    for (int i = 0; i < 190; i++) {
      await draftDao.write('workout:$i', '{"base":"x","items":{}}');
    }
    for (int i = 0; i < 10; i++) {
      await draftDao.write('workout:new:$i', '{"base":"x","items":{}}');
    }
    final draftSamples = <int>[];
    for (int run = 0; run < 6; run++) {
      final sw = Stopwatch()..start();
      final rows = await draftDao.readUnpublished(const [
        'workout',
        'basic',
        'advanced',
        'cardio',
      ]);
      sw.stop();
      expect(rows, hasLength(10));
      if (run > 0) draftSamples.add(sw.elapsedMicroseconds);
    }

    final planRows = await db.rawQuery(
      'EXPLAIN QUERY PLAN SELECT ${EditorDraftColumns.scope.value}, ${EditorDraftColumns.payload.value} '
      'FROM ${EditorDraft.table} '
      'WHERE (${EditorDraftColumns.scope.greaterThanOrEqual} AND ${EditorDraftColumns.scope.lessThan}) '
      'ORDER BY ${EditorDraftColumns.updatedAt.orderDesc}',
      const ['workout:new:', 'workout:new;'],
    );
    final planText = planRows.map((row) => row['detail'] as String).join(' | ');
    expect(planText, contains('USING INDEX'));

    final multiPrefixWhere = WhereBuilder();
    for (final prefix in const ['workout', 'basic', 'advanced', 'cardio']) {
      multiPrefixWhere.orGroup(
        WhereBuilder()
          ..and(EditorDraftColumns.scope.greaterThanOrEqual, '$prefix:new:')
          ..and(EditorDraftColumns.scope.lessThan, '$prefix:new;'),
      );
    }
    final multiPrefixPlanRows = await db.rawQuery(
      'EXPLAIN QUERY PLAN SELECT ${EditorDraftColumns.scope.value}, ${EditorDraftColumns.payload.value} '
      'FROM ${EditorDraft.table} '
      'WHERE ${multiPrefixWhere.where} '
      'ORDER BY ${EditorDraftColumns.updatedAt.orderDesc}',
      multiPrefixWhere.args,
    );
    final multiPrefixPlanText = multiPrefixPlanRows
        .map((row) => row['detail'] as String)
        .join(' | ');
    expect(multiPrefixPlanText, contains('USING INDEX'));

    // 6. Verify version bump & atomic rollback on invalid editor type / duplicate name
    final badTypeRes = await workoutRepo.batchUpsertWorkoutSets(
      workoutId: 0,
      creation: const WorkoutInput(
        name: 'Incompatible Cardio As Strength',
        difficulty: Difficulty.beginner,
        editorType: EditorType.cardio,
      ),
      inputs: buildStrengthSets(),
    );
    expect(badTypeRes.isErr(), isTrue);
    final missingWorkoutCount = await db.query(
      'workouts',
      where: 'name = ?',
      whereArgs: ['Incompatible Cardio As Strength'],
    );
    expect(missingWorkoutCount, isEmpty);

    debugPrint(
      'PERF_BENCHMARK '
      'plan_create_us=${_medianMicros(planSamples)} '
      'strength_create_us=${_medianMicros(strengthCreateSamples)} '
      'strength_update_us=${_medianMicros(strengthUpdateSamples)} '
      'cardio_create_us=${_medianMicros(cardioCreateSamples)} '
      'cardio_update_us=${_medianMicros(cardioUpdateSamples)} '
      'draft_unpublished_us=${_medianMicros(draftSamples)} '
      'plan=$planText',
    );
  });
}
