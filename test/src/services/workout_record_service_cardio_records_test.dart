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
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_exercise_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutRepository = WorkoutRepository.create();
  final workoutRecordRepository = WorkoutRecordRepository.create();
  final workoutPlanRecordRepository = WorkoutPlanRecordRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createCardioExercise(
    Database db, {
    String? name,
    CardioBaseMode defaultMode = CardioBaseMode.time,
    CardioUnitType unitType = CardioUnitType.distance,
    String unit = 'm',
  }) async {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: name ?? uniqueName('cardio-ex'),
        type: ExerciseType.cardio,
        difficulty: Difficulty.beginner,
      ),
      details: CardioExerciseDetails(
        defaultMode: defaultMode,
        unitType: unitType,
        unit: unit,
      ),
    );
  }

  Future<int> createStrengthExercise(Database db) async {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName('strength-ex'),
        type: ExerciseType.strength,
        difficulty: Difficulty.beginner,
      ),
      details: const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  Future<WorkoutDto> createSampleCardioWorkout(Database db) async {
    final runId = await createCardioExercise(
      db,
      name: uniqueName('Outdoor Running'),
      defaultMode: CardioBaseMode.time,
      unit: 'km',
    );
    final rowId = await createCardioExercise(
      db,
      name: uniqueName('Rowing'),
      defaultMode: CardioBaseMode.units,
      unit: 'm',
    );

    final created = await workoutRepository.createWorkout(
      WorkoutInput(
        name: uniqueName('Hybrid Cardio'),
        description: const Nullable('Warmup + intervals'),
        difficulty: Difficulty.intermediate,
        isFavorite: false,
        editorType: EditorType.cardio,
      ),
    );
    expect(created.isOk(), isTrue);

    final setsResult = await workoutRepository.batchUpsertCardioWorkoutSets(
      workoutId: created.value.id,
      inputs: [
        WorkoutCardioSetUpsertInput(
          position: 1,
          setType: CardioSetType.constant,
          restSecs: 60,
          rounds: 1,
          exercises: [
            WorkoutCardioSetExerciseUpsertInput(
              position: 1,
              exerciseId: runId,
              restSecs: 0,
              mode: CardioBaseMode.time,
              quantity: 600,
            ),
          ],
        ),
        WorkoutCardioSetUpsertInput(
          position: 2,
          setType: CardioSetType.interval,
          restSecs: 90,
          rounds: 2,
          exercises: [
            WorkoutCardioSetExerciseUpsertInput(
              position: 1,
              exerciseId: runId,
              restSecs: 30,
              mode: CardioBaseMode.time,
              quantity: 120,
            ),
            WorkoutCardioSetExerciseUpsertInput(
              position: 2,
              exerciseId: rowId,
              restSecs: 0,
              mode: CardioBaseMode.units,
              quantity: 500,
            ),
          ],
        ),
      ],
    );
    expect(setsResult.isOk(), isTrue);

    final fullWorkout = await workoutRepository.getWorkout(created.value.id);
    expect(fullWorkout.isOk(), isTrue);
    return fullWorkout.value;
  }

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

  group('Cardio workout record SQLite models', () {
    test('WorkoutCardioSetRecord round-trips map and Nullable copyWith', () {
      final model = WorkoutCardioSetRecord.create(
        workoutCardioSetId: 10,
        workoutRecordId: 20,
        roundNumber: 1,
        startedAt: 1000,
        totalRestSecs: 60,
        completedAt: 1300,
      );
      final mapped = WorkoutCardioSetRecord.fromMap({
        ...model.toMap(),
        'id': 99,
      });
      expect(mapped.id, 99);
      expect(mapped.totalRestSecs, 60);
      expect(mapped.completedAt, 1300);

      final cleared = mapped.copyWith(
        totalRestSecs: const Nullable(null),
        completedAt: const Nullable(null),
      );
      expect(cleared.totalRestSecs, isNull);
      expect(cleared.completedAt, isNull);
    });

    test('WorkoutCardioSetExerciseRecord round-trips map and rpe', () {
      final model = WorkoutCardioSetExerciseRecord.create(
        workoutCardioSetExerciseId: 11,
        workoutRecordId: 20,
        workoutCardioSetRecordId: 30,
        exerciseId: 40,
        position: 1,
        mode: CardioBaseMode.units,
        quantity: 500,
        durationSecs: 145,
        restSecs: 30,
        rpe: 9,
      );
      final mapped = WorkoutCardioSetExerciseRecord.fromMap({
        ...model.toMap(),
        'id': 77,
      });
      expect(mapped.id, 77);
      expect(mapped.mode, CardioBaseMode.units);
      expect(mapped.quantity, 500);
      expect(mapped.durationSecs, 145);
      expect(mapped.restSecs, 30);
      expect(mapped.rpe, 9);
    });
  });

  group('WorkoutRecordRepository cardio records', () {
    test('live upserts persist cardio rounds, exercise records, rest deltas, hydration, and cascade delete', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final block1 = workout.cardioSets![0];
      final block1Ex = block1.exercises![0];
      final block2 = workout.cardioSets![1];
      final block2Ex1 = block2.exercises![0];
      final block2Ex2 = block2.exercises![1];

      final startedAt = DateTime(2026, 6, 1, 9, 0);
      final recordRes = await workoutRecordRepository.getOrCreateWorkoutRecord(
        WorkoutRecordInput(workoutId: workout.id, startedAt: startedAt),
      );
      expect(recordRes.isOk(), isTrue);
      final recordId = recordRes.value.id;

      // Round 1 of block 1 (time-based)
      final set1Res = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: block1.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: startedAt,
              completedAt: Nullable(startedAt.add(const Duration(minutes: 10))),
            ),
          );
      expect(set1Res.isOk(), isTrue);

      final ex1Res = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: block1Ex.id,
              workoutRecordId: recordId,
              workoutCardioSetRecordId: set1Res.value.id,
              exerciseId: block1Ex.exerciseId,
              position: block1Ex.position,
              mode: CardioBaseMode.time,
              quantity: 615,
              durationSecs: 615,
              restSecs: 0,
              rpe: 7,
            ),
          );
      expect(ex1Res.isOk(), isTrue);

      // Update block 1 round rest to 55s -> workoutRecord.totalRestSecs updates
      final set1RestUpdate = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: block1.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: startedAt,
              totalRestSecs: const Nullable(55),
              completedAt: Nullable(startedAt.add(const Duration(minutes: 10))),
            ),
          );
      expect(set1RestUpdate.isOk(), isTrue);

      // Round 1 of block 2 (interval: time + exercise rest + units)
      final set2Res = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: block2.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: startedAt.add(const Duration(minutes: 11)),
              totalRestSecs: const Nullable(80),
              completedAt: Nullable(startedAt.add(const Duration(minutes: 15))),
            ),
          );
      expect(set2Res.isOk(), isTrue);

      final ex2aRes = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: block2Ex1.id,
              workoutRecordId: recordId,
              workoutCardioSetRecordId: set2Res.value.id,
              exerciseId: block2Ex1.exerciseId,
              position: block2Ex1.position,
              mode: CardioBaseMode.time,
              quantity: 120,
              durationSecs: 120,
              restSecs: 25,
              rpe: 8,
            ),
          );
      expect(ex2aRes.isOk(), isTrue);

      final ex2bRes = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: block2Ex2.id,
              workoutRecordId: recordId,
              workoutCardioSetRecordId: set2Res.value.id,
              exerciseId: block2Ex2.exerciseId,
              position: block2Ex2.position,
              mode: CardioBaseMode.units,
              quantity: 520,
              durationSecs: 105,
              restSecs: 0,
              rpe: 9,
            ),
          );
      expect(ex2bRes.isOk(), isTrue);

      final hydratedRes = await workoutRecordRepository.getWorkoutRecord(
        recordId,
      );
      expect(hydratedRes.isOk(), isTrue);
      final hydrated = hydratedRes.value;
      expect(hydrated.totalSets, 2);
      expect(hydrated.totalRestSecs, 55 + 80 + 25);
      expect(hydrated.cardioSetRecords, hasLength(2));
      expect(hydrated.cardioSetRecords![0].exerciseRecords, hasLength(1));
      expect(hydrated.cardioSetRecords![0].exerciseRecords![0].rpe, 7);
      expect(
        hydrated.cardioSetRecords![0].exerciseRecords![0].exercise,
        isNotNull,
      );
      expect(hydrated.cardioSetRecords![1].exerciseRecords, hasLength(2));
      expect(hydrated.cardioSetRecords![1].exerciseRecords![1].quantity, 520);
      expect(
        hydrated.cardioSetRecords![1].exerciseRecords![1].durationSecs,
        105,
      );
      expect(hydrated.cardioSetRecords![1].exerciseRecords![1].rpe, 9);

      // Cascade delete parent workout record
      final deletedRes = await workoutRecordRepository.deleteWorkoutRecord(
        recordId,
      );
      expect(deletedRes.isOk(), isTrue);

      final remainingSetRows = await db.query(WorkoutCardioSetRecord.table);
      final remainingExRows = await db.query(
        WorkoutCardioSetExerciseRecord.table,
      );
      expect(remainingSetRows, isEmpty);
      expect(remainingExRows, isEmpty);
    });

    test('rejects invalid RPE, zero units quantity, and strength exercises in cardio records', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final strengthExId = await createStrengthExercise(db);
      final block2 = workout.cardioSets![1];
      final unitsEx = block2.exercises![1];

      final startedAt = DateTime(2026, 6, 1, 9, 0);
      final rec = await workoutRecordRepository.getOrCreateWorkoutRecord(
        WorkoutRecordInput(workoutId: workout.id, startedAt: startedAt),
      );
      final setRec = await workoutRecordRepository.upsertWorkoutCardioSetRecord(
        WorkoutCardioSetRecordInput(
          workoutCardioSetId: block2.id,
          workoutRecordId: rec.value.id,
          roundNumber: 1,
          startedAt: startedAt,
        ),
      );
      expect(setRec.isOk(), isTrue);

      final invalidRpe = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: unitsEx.id,
              workoutRecordId: rec.value.id,
              workoutCardioSetRecordId: setRec.value.id,
              exerciseId: unitsEx.exerciseId,
              position: 2,
              mode: CardioBaseMode.units,
              quantity: 500,
              durationSecs: 100,
              rpe: 11,
            ),
          );
      expect(invalidRpe.isErr(), isTrue);
      expect(invalidRpe.error.type, OperationErrorTypes.invalidInput);

      final zeroUnits = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: unitsEx.id,
              workoutRecordId: rec.value.id,
              workoutCardioSetRecordId: setRec.value.id,
              exerciseId: unitsEx.exerciseId,
              position: 2,
              mode: CardioBaseMode.units,
              quantity: 0,
              durationSecs: 100,
              rpe: 8,
            ),
          );
      expect(zeroUnits.isErr(), isTrue);
      expect(zeroUnits.error.type, OperationErrorTypes.invalidInput);

      final wrongType = await workoutRecordRepository
          .upsertWorkoutCardioSetExerciseRecord(
            WorkoutCardioSetExerciseRecordInput(
              workoutCardioSetExerciseId: unitsEx.id,
              workoutRecordId: rec.value.id,
              workoutCardioSetRecordId: setRec.value.id,
              exerciseId: strengthExId,
              position: 2,
              mode: CardioBaseMode.units,
              quantity: 500,
              durationSecs: 100,
              rpe: 8,
            ),
          );
      expect(wrongType.isErr(), isTrue);
      expect(wrongType.error.type, OperationErrorTypes.invalidInput);
    });

    test('batchCreateWorkoutRecord and batchUpdateWorkoutRecord persist and replace cardio records atomically', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final block1 = workout.cardioSets![0];
      final block1Ex = block1.exercises![0];
      final block2 = workout.cardioSets![1];
      final block2Ex1 = block2.exercises![0];
      final block2Ex2 = block2.exercises![1];

      final start = DateTime(2026, 6, 2, 8, 0);
      final end = DateTime(2026, 6, 2, 8, 30);

      // Reject strength payload on cardio workout
      final mismatch = await workoutRecordRepository.batchCreateWorkoutRecord(
        WorkoutRecordBatchInput(
          workoutId: workout.id,
          version: workout.version,
          startedAt: start,
          completedAt: end,
          sets: [
            WorkoutSetRecordBatchInput(
              workoutSetId: 1,
              setNumber: 1,
              startedAt: start,
              completedAt: end,
              totalRestSecs: 60,
              exercises: const [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: 1,
                  exerciseId: 1,
                  position: 1,
                  reps: 10,
                  weight: 10000,
                  difficulty: WorkoutSetExerciseDifficulty(
                    value: 8,
                    type: WorkoutSetExerciseDifficultyType.rpe,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
      expect(mismatch.isErr(), isTrue);
      expect(mismatch.error.type, OperationErrorTypes.invalidInput);

      final created = await workoutRecordRepository.batchCreateWorkoutRecord(
        WorkoutRecordBatchInput(
          workoutId: workout.id,
          version: workout.version,
          startedAt: start,
          completedAt: end,
          cardioSets: [
            WorkoutCardioSetRecordBatchInput(
              workoutCardioSetId: block1.id,
              roundNumber: 1,
              startedAt: start,
              completedAt: end,
              totalRestSecs: 60,
              exercises: [
                WorkoutCardioSetExerciseRecordBatchInput(
                  workoutCardioSetExerciseId: block1Ex.id,
                  exerciseId: block1Ex.exerciseId,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 600,
                  durationSecs: 600,
                  restSecs: 0,
                  rpe: 7,
                ),
              ],
            ),
            WorkoutCardioSetRecordBatchInput(
              workoutCardioSetId: block2.id,
              roundNumber: 1,
              startedAt: start,
              completedAt: end,
              totalRestSecs: 90,
              exercises: [
                WorkoutCardioSetExerciseRecordBatchInput(
                  workoutCardioSetExerciseId: block2Ex1.id,
                  exerciseId: block2Ex1.exerciseId,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 120,
                  durationSecs: 120,
                  restSecs: 30,
                  rpe: 8,
                ),
                WorkoutCardioSetExerciseRecordBatchInput(
                  workoutCardioSetExerciseId: block2Ex2.id,
                  exerciseId: block2Ex2.exerciseId,
                  position: 2,
                  mode: CardioBaseMode.units,
                  quantity: 500,
                  durationSecs: 110,
                  restSecs: 0,
                  rpe: 9,
                ),
              ],
            ),
          ],
        ),
      );
      expect(created.isOk(), isTrue);
      expect(created.value.totalSets, 2);
      expect(created.value.totalRestSecs, 60 + 90 + 30);

      final updated = await workoutRecordRepository.batchUpdateWorkoutRecord(
        created.value.id,
        WorkoutRecordBatchInput(
          workoutId: workout.id,
          version: workout.version,
          startedAt: start,
          completedAt: end.add(const Duration(minutes: 5)),
          cardioSets: [
            WorkoutCardioSetRecordBatchInput(
              workoutCardioSetId: block1.id,
              roundNumber: 1,
              startedAt: start,
              completedAt: end.add(const Duration(minutes: 5)),
              totalRestSecs: 45,
              exercises: [
                WorkoutCardioSetExerciseRecordBatchInput(
                  workoutCardioSetExerciseId: block1Ex.id,
                  exerciseId: block1Ex.exerciseId,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 630,
                  durationSecs: 630,
                  restSecs: 0,
                  rpe: 10,
                ),
              ],
            ),
          ],
        ),
      );
      expect(updated.isOk(), isTrue);
      expect(updated.value.totalSets, 1);
      expect(updated.value.totalRestSecs, 45);
      expect(updated.value.cardioSetRecords, hasLength(1));
      expect(
        updated.value.cardioSetRecords![0].exerciseRecords![0].durationSecs,
        630,
      );
      expect(updated.value.cardioSetRecords![0].exerciseRecords![0].rpe, 10);
    });
  });

  group('ActiveWorkoutCubit cardio progression', () {
    test('walks through constant and multi-round interval blocks, logs RPE/rest, and auto-completes', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(workout.id);
      expect(cubit.state.isCardio, isTrue);
      expect(cubit.state.totalSets, 3); // 1 constant + 2 interval rounds
      expect(cubit.state.totalCurrentSet, 1);
      expect(cubit.state.currentCardioSet?.id, workout.cardioSets![0].id);

      // Log block 1 round 1 -> start round rest -> advance to block 2 round 1 ex 1
      await cubit.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 600,
        durationSecs: 600,
        roundNumber: 1,
        rpe: 7,
        markRoundCompleted: true,
      );
      cubit.startRest(recommendedSecs: 60, isRoundRest: true);
      expect(cubit.state.isResting, isTrue);
      expect(cubit.state.pendingRestSecs, 60);
      expect(cubit.state.isRoundRest, isTrue);

      cubit.nextExercise();
      expect(cubit.state.isResting, isFalse);
      expect(cubit.state.pendingRestSecs, isNull);
      expect(cubit.state.currentSetPosition, 1);
      expect(cubit.state.currentSetNumber, 1);
      expect(cubit.state.currentExercisePosition, 0);
      expect(cubit.state.totalCurrentSet, 2);
      final block2Round1StartedAt = cubit.state.currentSetStartedAt;

      // Log block 2 round 1 ex 1 -> exercise rest -> ex 2
      await cubit.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 120,
        durationSecs: 120,
        roundNumber: 1,
        rpe: 8,
        exerciseRestSecs: 30,
      );
      cubit.startRest(recommendedSecs: 30, isRoundRest: false);
      expect(cubit.state.isRoundRest, isFalse);
      cubit.nextExercise();
      expect(cubit.state.currentSetPosition, 1);
      expect(cubit.state.currentSetNumber, 1);
      expect(cubit.state.currentExercisePosition, 1);
      expect(cubit.state.currentSetStartedAt, block2Round1StartedAt);

      // Log block 2 round 1 ex 2 -> advance to block 2 round 2 ex 1
      await cubit.logCardioExerciseSet(
        position: 2,
        mode: CardioBaseMode.units,
        quantity: 525,
        durationSecs: 100,
        roundNumber: 1,
        rpe: 9,
        roundRestSecs: 85,
        markRoundCompleted: true,
      );
      cubit.nextExercise();
      expect(cubit.state.currentSetPosition, 1);
      expect(cubit.state.currentSetNumber, 2);
      expect(cubit.state.currentExercisePosition, 0);
      expect(cubit.state.totalCurrentSet, 3);
      // Latest matching cardio exercise record carries previous round's RPE
      expect(cubit.state.latestMatchingCardioExerciseRecord?.rpe, 8);

      // Advance to round 2 ex 2 -> check units carry-over
      cubit.nextExercise();
      expect(cubit.state.currentExercisePosition, 1);
      expect(cubit.state.latestMatchingCardioExerciseRecord?.quantity, 525);
      expect(cubit.state.latestMatchingCardioExerciseRecord?.rpe, 9);

      // Final nextExercise auto-completes the workout
      cubit.nextExercise();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cubit.state.isCompleted, isTrue);
      expect(cubit.state.workoutRecord?.completedAt, isNotNull);
    });

    test('upsertWorkoutCardioSetRecord preserves initial startedAt across multi-exercise round updates', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final intervalBlock = workout.cardioSets![1];

      final workoutStartedAt = DateTime(2026, 6, 1, 9, 0);
      final recordRes = await workoutRecordRepository.getOrCreateWorkoutRecord(
        WorkoutRecordInput(workoutId: workout.id, startedAt: workoutStartedAt),
      );
      expect(recordRes.isOk(), isTrue);
      final recordId = recordRes.value.id;

      final ex1StartedAt = DateTime(2026, 6, 1, 9, 10, 0);
      final ex2StartedAt = DateTime(2026, 6, 1, 9, 13, 0);
      final roundCompletedAt = DateTime(2026, 6, 1, 9, 15, 0);

      final firstUpsert = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: intervalBlock.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: ex1StartedAt,
            ),
          );
      expect(firstUpsert.isOk(), isTrue);
      expect(firstUpsert.value.startedAt, ex1StartedAt);

      final secondUpsert = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: intervalBlock.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: ex2StartedAt,
              totalRestSecs: const Nullable(45),
              completedAt: Nullable(roundCompletedAt),
            ),
          );
      expect(secondUpsert.isOk(), isTrue);
      expect(secondUpsert.value.startedAt, ex1StartedAt);
      expect(secondUpsert.value.completedAt, roundCompletedAt);
      expect(secondUpsert.value.totalRestSecs, 45);

      // Subsequent update without completedAt keeps both startedAt and completedAt
      final thirdUpsert = await workoutRecordRepository
          .upsertWorkoutCardioSetRecord(
            WorkoutCardioSetRecordInput(
              workoutCardioSetId: intervalBlock.id,
              workoutRecordId: recordId,
              roundNumber: 1,
              startedAt: ex2StartedAt.add(const Duration(minutes: 1)),
              totalRestSecs: const Nullable(50),
            ),
          );
      expect(thirdUpsert.isOk(), isTrue);
      expect(thirdUpsert.value.startedAt, ex1StartedAt);
      expect(thirdUpsert.value.completedAt, roundCompletedAt);
      expect(thirdUpsert.value.totalRestSecs, 50);
    });

    test('startWorkout resumes an in-progress cardio workout at the next unlogged exercise and preserves mid-round startedAt', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);

      final firstSession = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(firstSession.close);

      await firstSession.startWorkout(workout.id);
      final originalRecordId = firstSession.state.workoutRecord!.id;

      // Complete Block 1 Round 1 Exercise 1
      await firstSession.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 600,
        durationSecs: 600,
        roundNumber: 1,
        rpe: 7,
        roundRestSecs: 45,
        markRoundCompleted: true,
      );

      // Resume in a fresh cubit -> should land on Block 2, Round 1, Exercise 1
      final resumedAfterBlock1 = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedAfterBlock1.close);

      await resumedAfterBlock1.startWorkout(workout.id);
      expect(resumedAfterBlock1.state.workoutRecord?.id, originalRecordId);
      expect(resumedAfterBlock1.state.currentSetPosition, 1);
      expect(resumedAfterBlock1.state.currentSetNumber, 1);
      expect(resumedAfterBlock1.state.currentExercisePosition, 0);

      // Log Block 2 Round 1 Exercise 1 (leaving Exercise 2 unlogged)
      await resumedAfterBlock1.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 120,
        durationSecs: 120,
        roundNumber: 1,
        rpe: 8,
        exerciseRestSecs: 30,
      );
      final loggedRound1StartedAt = resumedAfterBlock1
          .state
          .workoutRecord!
          .cardioSetRecords!
          .firstWhere((r) => r.workoutCardioSetId == workout.cardioSets![1].id)
          .startedAt;

      // Resume mid-round -> should land on Block 2, Round 1, Exercise 2
      // and preserve the round's original startedAt
      final resumedMidRound = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedMidRound.close);

      await resumedMidRound.startWorkout(workout.id);
      expect(resumedMidRound.state.workoutRecord?.id, originalRecordId);
      expect(resumedMidRound.state.currentSetPosition, 1);
      expect(resumedMidRound.state.currentSetNumber, 1);
      expect(resumedMidRound.state.currentExercisePosition, 1);
      expect(resumedMidRound.state.currentSetStartedAt, loggedRound1StartedAt);
      expect(resumedMidRound.state.isPendingCompletion, isFalse);
    });

    test('startWorkout resumes a fully logged cardio workout in pending completion without overwriting final exercise', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);

      final firstSession = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(firstSession.close);

      await firstSession.startWorkout(workout.id);
      final originalRecordId = firstSession.state.workoutRecord!.id;

      // Block 1, Round 1, Ex 1
      await firstSession.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 600,
        durationSecs: 600,
        roundNumber: 1,
        rpe: 7,
        roundRestSecs: 60,
        markRoundCompleted: true,
      );
      firstSession.nextExercise();

      // Block 2, Round 1, Ex 1
      await firstSession.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 120,
        durationSecs: 120,
        roundNumber: 1,
        rpe: 8,
        exerciseRestSecs: 30,
      );
      firstSession.nextExercise();

      // Block 2, Round 1, Ex 2
      await firstSession.logCardioExerciseSet(
        position: 2,
        mode: CardioBaseMode.units,
        quantity: 525,
        durationSecs: 100,
        roundNumber: 1,
        rpe: 9,
        roundRestSecs: 85,
        markRoundCompleted: true,
      );
      firstSession.nextExercise();

      // Block 2, Round 2, Ex 1
      await firstSession.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 118,
        durationSecs: 118,
        roundNumber: 2,
        rpe: 9,
        exerciseRestSecs: 25,
      );
      firstSession.nextExercise();

      // Block 2, Round 2, Ex 2 (final exercise logged, simulate crash before completeWorkout)
      await firstSession.logCardioExerciseSet(
        position: 2,
        mode: CardioBaseMode.units,
        quantity: 540,
        durationSecs: 105,
        roundNumber: 2,
        rpe: 10,
        markRoundCompleted: true,
      );

      // Reopen in a fresh cubit -> should enter pending completion instead of repeating final exercise
      final resumed = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumed.close);

      await resumed.startWorkout(workout.id);
      expect(resumed.state.workoutRecord?.id, originalRecordId);
      expect(resumed.state.isPendingCompletion, isTrue);
      expect(resumed.state.isCompleted, isFalse);
      expect(resumed.state.progress, 1.0);

      // Finishing directly completes the workout while preserving the final exercise values
      await resumed.completeWorkout();
      expect(resumed.state.isCompleted, isTrue);
      expect(resumed.state.isPendingCompletion, isFalse);
      expect(resumed.state.workoutRecord?.completedAt, isNotNull);

      final hydrated = await workoutRecordRepository.getWorkoutRecord(
        originalRecordId,
      );
      expect(hydrated.isOk(), isTrue);
      expect(hydrated.value.completedAt, isNotNull);
      final finalRound = hydrated.value.cardioSetRecords!.firstWhere(
        (r) =>
            r.workoutCardioSetId == workout.cardioSets![1].id &&
            r.roundNumber == 2,
      );
      final finalExercise = finalRound.exerciseRecords!.firstWhere(
        (e) => e.position == 2,
      );
      expect(finalExercise.quantity, 540);
      expect(finalExercise.durationSecs, 105);
      expect(finalExercise.rpe, 10);
    });

    test('startWorkout emits error instead of resetting cursor when record hydration fails', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);

      // Log block 1 so an in-progress record exists with completed rounds
      final firstSession = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(firstSession.close);
      await firstSession.startWorkout(workout.id);
      await firstSession.logCardioExerciseSet(
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 600,
        durationSecs: 600,
        roundNumber: 1,
        rpe: 7,
        markRoundCompleted: true,
      );

      // Build a repository whose getOrCreateWorkoutRecord succeeds,
      // but whose getWorkoutRecord fails while hydrating cardio set records.
      final helper = DatabaseHelper();
      final failingHydrationRepo = WorkoutRecordRepository(
        workoutRecordDao: Dao<WorkoutRecord>(
          databaseHelper: helper,
          tableName: WorkoutRecord.table,
          fromMap: WorkoutRecord.fromMap,
        ),
        setRecordDao: Dao<WorkoutSetRecord>(
          databaseHelper: helper,
          tableName: WorkoutSetRecord.table,
          fromMap: WorkoutSetRecord.fromMap,
        ),
        setExerciseRecordDao: Dao<WorkoutSetExerciseRecord>(
          databaseHelper: helper,
          tableName: WorkoutSetExerciseRecord.table,
          fromMap: WorkoutSetExerciseRecord.fromMap,
        ),
        cardioSetRecordDao: Dao<WorkoutCardioSetRecord>(
          databaseHelper: helper,
          tableName: 'missing_cardio_set_records_table',
          fromMap: WorkoutCardioSetRecord.fromMap,
        ),
        cardioSetExerciseRecordDao: Dao<WorkoutCardioSetExerciseRecord>(
          databaseHelper: helper,
          tableName: WorkoutCardioSetExerciseRecord.table,
          fromMap: WorkoutCardioSetExerciseRecord.fromMap,
        ),
        workoutDao: Dao<Workout>(
          databaseHelper: helper,
          tableName: Workout.table,
          fromMap: Workout.fromMap,
        ),
        exerciseDao: Dao<Exercise>(
          databaseHelper: helper,
          tableName: Exercise.table,
          fromMap: Exercise.fromMap,
        ),
        strengthExerciseDao: Dao<StrengthExercise>(
          databaseHelper: helper,
          tableName: StrengthExercise.table,
          fromMap: StrengthExercise.fromMap,
        ),
        cardioExerciseDao: Dao<CardioExercise>(
          databaseHelper: helper,
          tableName: CardioExercise.table,
          fromMap: CardioExercise.fromMap,
        ),
      );

      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: failingHydrationRepo,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(workout.id);
      expect(cubit.state.error, isNotNull);
      expect(cubit.state.error?.type, SingleErrorTypes.operationFailure.name);
      expect(cubit.state.workoutRecord, isNull);
      expect(cubit.state.isLoading, isFalse);
    });

    test('logWorkoutCardioExercise rolls back round and aggregate writes atomically when exercise persistence fails', () async {
      final db = await testDatabase.db;
      final workout = await createSampleCardioWorkout(db);
      final intervalBlock = workout.cardioSets![1];
      final ex1 = intervalBlock.exercises![0];
      final ex2 = intervalBlock.exercises![1];

      final workoutStartedAt = DateTime(2026, 6, 1, 9, 0);
      final recordRes = await workoutRecordRepository.getOrCreateWorkoutRecord(
        WorkoutRecordInput(workoutId: workout.id, startedAt: workoutStartedAt),
      );
      expect(recordRes.isOk(), isTrue);
      final recordId = recordRes.value.id;

      // 1. Failing exercise upsert on a brand-new round (invalid FK id 999999)
      // must roll back round insertion and workout totals completely.
      final failedNewRound = await workoutRecordRepository
          .logWorkoutCardioExercise(
            WorkoutCardioExerciseLogInput(
              workoutRecordId: recordId,
              workoutCardioSetId: intervalBlock.id,
              workoutCardioSetExerciseId: 999999,
              exerciseId: ex1.exerciseId,
              roundNumber: 1,
              position: 1,
              mode: CardioBaseMode.time,
              quantity: 120,
              durationSecs: 120,
              rpe: 8,
              exerciseRestSecs: 30,
              roundRestSecs: 45,
              startedAt: workoutStartedAt,
              completedAt: workoutStartedAt.add(const Duration(minutes: 2)),
            ),
          );
      expect(failedNewRound.isErr(), isTrue);

      final afterNewRoundFail = await workoutRecordRepository.getWorkoutRecord(
        recordId,
      );
      expect(afterNewRoundFail.isOk(), isTrue);
      expect(afterNewRoundFail.value.cardioSetRecords, isNull);
      expect(afterNewRoundFail.value.totalSets, 0);
      expect(afterNewRoundFail.value.totalRestSecs, 0);

      // 2. Log exercise 1 of round 1 successfully (round remains incomplete).
      final firstLog = await workoutRecordRepository.logWorkoutCardioExercise(
        WorkoutCardioExerciseLogInput(
          workoutRecordId: recordId,
          workoutCardioSetId: intervalBlock.id,
          workoutCardioSetExerciseId: ex1.id,
          exerciseId: ex1.exerciseId,
          roundNumber: 1,
          position: 1,
          mode: CardioBaseMode.time,
          quantity: 120,
          durationSecs: 120,
          rpe: 8,
          exerciseRestSecs: 30,
          startedAt: workoutStartedAt,
        ),
      );
      expect(firstLog.isOk(), isTrue);

      // 3. Failing final-exercise save with completedAt & roundRestSecs must NOT
      // leave the existing round marked completed or mutate workout totals.
      final failedFinalExercise = await workoutRecordRepository
          .logWorkoutCardioExercise(
            WorkoutCardioExerciseLogInput(
              workoutRecordId: recordId,
              workoutCardioSetId: intervalBlock.id,
              workoutCardioSetExerciseId: 999999,
              exerciseId: ex2.exerciseId,
              roundNumber: 1,
              position: 2,
              mode: CardioBaseMode.units,
              quantity: 500,
              durationSecs: 110,
              rpe: 9,
              roundRestSecs: 90,
              startedAt: workoutStartedAt.add(const Duration(minutes: 3)),
              completedAt: workoutStartedAt.add(const Duration(minutes: 5)),
            ),
          );
      expect(failedFinalExercise.isErr(), isTrue);

      final afterExistingRoundFail = await workoutRecordRepository
          .getWorkoutRecord(recordId);
      expect(afterExistingRoundFail.isOk(), isTrue);
      expect(afterExistingRoundFail.value.cardioSetRecords, hasLength(1));
      final round1 = afterExistingRoundFail.value.cardioSetRecords!.first;
      expect(round1.completedAt, isNull);
      expect(round1.totalRestSecs, isNull);
      expect(round1.exerciseRecords, hasLength(1));
      expect(afterExistingRoundFail.value.totalSets, 1);
      expect(afterExistingRoundFail.value.totalRestSecs, 30);
    });

    test('startWorkout preserves skipped-group navigation checkpoint when resuming strength workouts', () async {
      final db = await testDatabase.db;
      final ex1Id = await createStrengthExercise(db);
      final ex2Id = await createStrengthExercise(db);

      final created = await workoutRepository.createWorkout(
        WorkoutInput(
          name: uniqueName('Strength Optional Skip'),
          description: const Nullable(
            'Group 1 optional set skipped to Group 2',
          ),
          difficulty: Difficulty.intermediate,
          editorType: EditorType.advanced,
        ),
      );
      expect(created.isOk(), isTrue);

      final setsResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: created.value.id,
        inputs: [
          WorkoutSetUpsertInput(
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 1,
            maxSets: 2,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                minReps: 8,
                exerciseId: ex1Id,
              ),
            ],
          ),
          WorkoutSetUpsertInput(
            position: 2,
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                minReps: 10,
                exerciseId: ex2Id,
              ),
            ],
          ),
        ],
      );
      expect(setsResult.isOk(), isTrue);

      final fetched = await workoutRepository.getWorkout(created.value.id);
      expect(fetched.isOk(), isTrue);
      final workout = fetched.value;

      final firstSession = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(firstSession.close);

      await firstSession.startWorkout(workout.id);
      final originalRecordId = firstSession.state.workoutRecord!.id;

      // Complete required set 1 of group 0 -> moves to optional set 2 of group 0
      await firstSession.logExerciseSet(
        position: 1,
        reps: 8,
        weight: 60000,
        setNumber: 1,
        difficulty: const WorkoutSetExerciseDifficulty(
          value: 2,
          type: WorkoutSetExerciseDifficultyType.rir,
        ),
      );
      firstSession.nextExercise();
      expect(firstSession.state.currentSetPosition, 0);
      expect(firstSession.state.currentSetNumber, 2);

      // Skip optional set 2 to advance to group 1, then simulate reopening before logging group 1
      await firstSession.skipToNextSet();
      expect(firstSession.state.currentSetPosition, 1);
      expect(firstSession.state.currentSetNumber, 1);

      final resumedAfterSkip = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedAfterSkip.close);

      await resumedAfterSkip.startWorkout(workout.id);
      expect(resumedAfterSkip.state.workoutRecord?.id, originalRecordId);
      expect(resumedAfterSkip.state.currentSetPosition, 1);
      expect(resumedAfterSkip.state.currentSetNumber, 1);
      expect(resumedAfterSkip.state.currentExercisePosition, 0);
      expect(resumedAfterSkip.state.isPendingCompletion, isFalse);

      // Logging set 1 of group 1 and reopening advances past checkpoint to group 1 set 2
      await resumedAfterSkip.logExerciseSet(
        position: 1,
        reps: 10,
        weight: 40000,
        setNumber: 1,
        difficulty: const WorkoutSetExerciseDifficulty(
          value: 2,
          type: WorkoutSetExerciseDifficultyType.rir,
        ),
      );

      final resumedAfterGroup1Set1 = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedAfterGroup1Set1.close);

      await resumedAfterGroup1Set1.startWorkout(workout.id);
      expect(resumedAfterGroup1Set1.state.currentSetPosition, 1);
      expect(resumedAfterGroup1Set1.state.currentSetNumber, 2);
      expect(resumedAfterGroup1Set1.state.currentExercisePosition, 0);
    });

    test('skipToNextSet does not advance UI and surfaces error when checkpoint write fails', () async {
      final db = await testDatabase.db;
      final ex1Id = await createStrengthExercise(db);
      final ex2Id = await createStrengthExercise(db);

      final created = await workoutRepository.createWorkout(
        WorkoutInput(
          name: uniqueName('Skip Failure Strength Workout'),
          description: const Nullable('Two groups with optional set 2'),
          difficulty: Difficulty.intermediate,
          editorType: EditorType.advanced,
        ),
      );
      expect(created.isOk(), isTrue);

      final setsResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: created.value.id,
        inputs: [
          WorkoutSetUpsertInput(
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 1,
            maxSets: 2,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                minReps: 8,
                exerciseId: ex1Id,
              ),
            ],
          ),
          WorkoutSetUpsertInput(
            position: 2,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                minReps: 10,
                exerciseId: ex2Id,
              ),
            ],
          ),
        ],
      );
      expect(setsResult.isOk(), isTrue);

      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(created.value.id);
      final recordId = cubit.state.workoutRecord!.id;

      // Complete required set 1 of group 0 -> moves to optional set 2
      await cubit.logExerciseSet(
        position: 1,
        reps: 8,
        weight: 50000,
        setNumber: 1,
        difficulty: const WorkoutSetExerciseDifficulty(
          value: 2,
          type: WorkoutSetExerciseDifficultyType.rir,
        ),
      );
      cubit.nextExercise();
      expect(cubit.state.currentSetPosition, 0);
      expect(cubit.state.currentSetNumber, 2);

      // Delete the underlying record so updateWorkoutRecordCursor returns notFound
      final deleted = await workoutRecordRepository.deleteWorkoutRecord(
        recordId,
      );
      expect(deleted.isOk(), isTrue);

      await cubit.skipToNextSet();

      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.error, isNotNull);
      expect(cubit.state.currentSetPosition, 0);
      expect(cubit.state.currentSetNumber, 2);
      expect(cubit.state.isPendingCompletion, isFalse);
      expect(cubit.state.isCompleted, isFalse);
    });
  });
}
