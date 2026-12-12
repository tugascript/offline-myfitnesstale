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
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutRepository = WorkoutRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createStrengthExercise(Database db) async {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName('strength'),
        difficulty: Difficulty.intermediate,
      ),
      details: const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  Future<int> createWorkout(
    Database db, {
    EditorType editorType = EditorType.basic,
    CreatedBy createdBy = CreatedBy.user,
  }) async {
    final workout = Workout.create(
      name: uniqueName('workout'),
      difficulty: Difficulty.intermediate,
      muscleGroups: const {MuscleGroup.push},
      muscles: const TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      editorType: editorType,
      createdBy: createdBy,
    );
    return db.insert(Workout.table, workout.toMap());
  }

  Future<int> createWorkoutRecord(
    Database db, {
    required int workoutId,
    required int version,
  }) async {
    final record = WorkoutRecord.create(
      workoutId: workoutId,
      totalSets: 1,
      totalReps: 10,
      muscleGroups: const {MuscleGroup.push},
      muscles: const TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      version: version,
      startedAt: 1700000000,
    );
    return db.insert(WorkoutRecord.table, record.toMap());
  }

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    await testDatabase.clearWorkoutTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test('batchUpsertWorkoutSets creates inline targets for default, per-set, alternative option, and 0g bodyweight', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    final result = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: primaryId,
              position: 1,
              minReps: 8,
              maxReps: 12,
              alternativeExerciseIds: [altId],
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 80000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  setNumber: 1,
                  targetReps: 8,
                  targetWeight: 90000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 2,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: altId,
              position: 1,
              minReps: 10,
              targets: [
                WorkoutSetExerciseTargetInput(
                  exerciseId: altId,
                  targetReps: 15,
                  targetWeight: 0,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(result.isOk(), isTrue);

    final loaded = await workoutRepository.getWorkout(
      workoutId,
      targetsAsOf: 1700000000,
    );
    expect(loaded.isOk(), isTrue);
    final sets = loaded.value.sets!;
    expect(sets, hasLength(2));

    final firstTargets = sets[0].exercises!.single.targets!;
    expect(firstTargets, hasLength(2));
    expect(firstTargets[0].exerciseId, primaryId);
    expect(firstTargets[0].setNumber, isNull);
    expect(firstTargets[0].targetReps, 10);
    expect(firstTargets[0].targetWeight, 80000);
    expect(firstTargets[1].setNumber, 1);
    expect(firstTargets[1].targetWeight, 90000);

    final secondTargets = sets[1].exercises!.single.targets!;
    expect(secondTargets, hasLength(1));
    expect(secondTargets.single.targetWeight, 0);
  });

  test('batchUpsertWorkoutSets in-place edit preserves targets when omitted, prunes orphans, and replaces when provided', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 4,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: primaryId,
              position: 1,
              minReps: 8,
              alternativeExerciseIds: [altId],
              targets: [
                const WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
                const WorkoutSetExerciseTargetInput(
                  setNumber: 4,
                  targetReps: 6,
                  targetWeight: 85000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: altId,
                  targetReps: 12,
                  targetWeight: 30000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final initialWorkout = (await workoutRepository.getWorkout(workoutId))
        .value;
    final setId = initialWorkout.sets!.single.id;
    final setExerciseId = initialWorkout.sets!.single.exercises!.single.id;

    // Shrink maxSets to 2 and remove altId while omitting targets -> prunes setNumber 4 & altId, keeps default.
    final pruneResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: setId,
          setType: WorkoutSetType.standard,
          minSets: 2,
          maxSets: 2,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: setExerciseId,
              exerciseId: primaryId,
              position: 1,
              minReps: 8,
            ),
          ],
        ),
      ],
    );
    expect(pruneResult.isOk(), isTrue);

    final afterPrune = (await workoutRepository.getWorkout(workoutId)).value;
    final prunedTargets = afterPrune.sets!.single.exercises!.single.targets!;
    expect(prunedTargets, hasLength(1));
    expect(prunedTargets.single.exerciseId, primaryId);
    expect(prunedTargets.single.setNumber, isNull);
    expect(prunedTargets.single.targetWeight, 70000);

    // Explicit empty targets replaces and clears existing targets.
    final clearResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: setId,
          setType: WorkoutSetType.standard,
          minSets: 2,
          maxSets: 2,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: setExerciseId,
              exerciseId: primaryId,
              position: 1,
              minReps: 8,
              targets: const [],
            ),
          ],
        ),
      ],
    );
    expect(clearResult.isOk(), isTrue);

    final afterClear = (await workoutRepository.getWorkout(workoutId)).value;
    expect(afterClear.sets!.single.exercises!.single.targets, isNull);
  });

  test('batchUpsertWorkoutSets version bump preserves v1 targets and carries forward or replaces on v2', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final exA = await createStrengthExercise(db);
    final exB = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: exA,
              position: 1,
              minReps: 8,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 8,
                  targetWeight: 60000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  setNumber: 3,
                  targetReps: 6,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 2,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: exB,
              position: 1,
              minReps: 10,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 40000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final v1Workout = (await workoutRepository.getWorkout(workoutId)).value;
    final v1Set1 = v1Workout.sets![0];
    final v1Set2 = v1Workout.sets![1];
    await createWorkoutRecord(db, workoutId: workoutId, version: 1);

    // Version bump: set 1 omits targets (carries forward filtered to minSets=2), set 2 provides fresh targets.
    final bumpResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: v1Set1.id,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: v1Set1.exercises!.single.id,
              exerciseId: exA,
              position: 1,
              minReps: 8,
            ),
          ],
        ),
        WorkoutSetUpsertInput(
          id: v1Set2.id,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 2,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: v1Set2.exercises!.single.id,
              exerciseId: exB,
              position: 1,
              minReps: 10,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 12,
                  targetWeight: 45000,
                  effectiveFrom: 1700500000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(bumpResult.isOk(), isTrue);

    // v1 remains completely intact.
    final v1Reloaded = (await workoutRepository.getWorkout(
      workoutId,
      version: 1,
    )).value;
    expect(v1Reloaded.version, 1);
    expect(v1Reloaded.sets![0].exercises!.single.targets, hasLength(2));
    expect(
      v1Reloaded.sets![1].exercises!.single.targets!.single.targetWeight,
      40000,
    );

    // v2 carried forward set 1 default (pruned setNumber 3 > 2) and wrote fresh set 2 targets.
    final v2Reloaded = (await workoutRepository.getWorkout(
      workoutId,
      version: 2,
    )).value;
    expect(v2Reloaded.version, 2);
    final v2Set1Targets = v2Reloaded.sets![0].exercises!.single.targets!;
    expect(v2Set1Targets, hasLength(1));
    expect(v2Set1Targets.single.setNumber, isNull);
    expect(v2Set1Targets.single.targetWeight, 60000);
    final v2Set2Targets = v2Reloaded.sets![1].exercises!.single.targets!;
    expect(v2Set2Targets, hasLength(1));
    expect(v2Set2Targets.single.targetWeight, 45000);
  });

  test(
    'createWorkouts persists initial targets and validates them atomically',
    () async {
      final db = await testDatabase.db;
      final exId = await createStrengthExercise(db);
      final rawExercise = Exercise.fromMap(
        (await db.query(
          Exercise.table,
          where: ExerciseColumns.id.equal,
          whereArgs: [exId],
        )).single,
      );
      final exDto = ExerciseDto.fromModel(
        rawExercise,
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );

      final invalidResult = await workoutRepository.createWorkouts([
        WorkoutRegistrationInput(
          name: 'Invalid Target Seed',
          description: 'Seed workout',
          difficulty: Difficulty.beginner,
          sets: [
            WorkoutSetRegistrationInput(
              setType: WorkoutSetType.standard,
              minSets: 2,
              recommendedRestSecs: 60,
              exercises: [
                WorkoutSetExerciseRegistrationInput(
                  exercise: exDto,
                  minReps: 10,
                  targets: const [
                    WorkoutSetExerciseTargetInput(
                      setNumber: 3,
                      targetReps: 10,
                      targetWeight: 50000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ]);
      expect(invalidResult.isErr(), isTrue);
      expect(invalidResult.error.type, OperationErrorTypes.invalidInput);
      expect(await db.query(Workout.table), isEmpty);

      final validResult = await workoutRepository.createWorkouts([
        WorkoutRegistrationInput(
          name: 'Valid Target Seed',
          description: 'Seed workout',
          difficulty: Difficulty.beginner,
          sets: [
            WorkoutSetRegistrationInput(
              setType: WorkoutSetType.standard,
              minSets: 3,
              recommendedRestSecs: 60,
              exercises: [
                WorkoutSetExerciseRegistrationInput(
                  exercise: exDto,
                  minReps: 10,
                  targets: const [
                    WorkoutSetExerciseTargetInput(
                      targetReps: 10,
                      targetWeight: 50000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ], createdBy: CreatedBy.system);
      expect(validResult.isOk(), isTrue);
      final created = validResult.value.single;
      final targetDto = created.sets!.single.exercises!.single.targets!.single;
      expect(targetDto.targetWeight, 50000);
      expect(targetDto.targetReps, 10);
    },
  );

  test('upsertWorkoutTargets supports post-edit on seeded/recorded workouts without version bump, appends/updates/no-ops, and deleteWorkoutTarget works', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(
      db,
      editorType: EditorType.basic,
      createdBy: CreatedBy.system,
    );
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: primaryId,
              position: 1,
              minReps: 8,
              alternativeExerciseIds: [altId],
            ),
          ],
        ),
      ],
    );
    await createWorkoutRecord(db, workoutId: workoutId, version: 1);

    final workout = (await workoutRepository.getWorkout(workoutId)).value;
    final setExerciseId = workout.sets!.single.exercises!.single.id;

    // 1. Insert initial target at t1 (exerciseId omitted -> defaults to primaryId).
    final r1 = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700000000,
        ),
      ],
    );
    expect(r1.isOk(), isTrue);
    expect(r1.value.single.exerciseId, primaryId);

    // 2. Same effectiveFrom -> updates in place.
    final r2 = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 12,
          targetWeight: 62500,
          effectiveFrom: 1700000000,
        ),
      ],
    );
    expect(r2.isOk(), isTrue);
    expect(r2.value.single.id, r1.value.single.id);
    expect(r2.value.single.targetWeight, 62500);

    // 3. Different effectiveFrom with identical active values -> no-op (no duplicate row).
    final r3 = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 12,
          targetWeight: 62500,
          effectiveFrom: 1700100000,
        ),
      ],
    );
    expect(r3.isOk(), isTrue);
    expect(r3.value.single.id, r1.value.single.id);

    // 4. Later effectiveFrom with changed values + altId per-set -> appends new rows.
    final r4 = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 67500,
          effectiveFrom: 1700200000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          exerciseId: altId,
          setNumber: 2,
          targetReps: 12,
          targetWeight: 25000,
          effectiveFrom: 1700200000,
        ),
      ],
    );
    expect(r4.isOk(), isTrue);
    expect(r4.value, hasLength(2));
    expect(r4.value.first.id, isNot(r1.value.single.id));

    // Version must remain 1!
    final reloaded = (await workoutRepository.getWorkout(workoutId)).value;
    expect(reloaded.version, 1);

    // History queries & targetsAsOf.
    final asOfEarly = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1700050000,
    )).value;
    expect(asOfEarly.single.exercises!.single.targets, hasLength(1));
    expect(
      asOfEarly.single.exercises!.single.targets!.single.targetWeight,
      62500,
    );

    final asOfBeforeFirst = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1699999999,
    )).value;
    expect(asOfBeforeFirst.single.exercises!.single.targets, isNull);

    final asOfLatest = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1700200000,
    )).value;
    expect(asOfLatest.single.exercises!.single.targets, hasLength(2));

    final fullHistory =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
        )).value;
    expect(fullHistory, hasLength(3));

    final defaultOnlyHistory =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: primaryId,
          setNumber: const Nullable(null),
        )).value;
    expect(defaultOnlyHistory, hasLength(2));
    expect(defaultOnlyHistory.first.effectiveFrom, 1700200000);
    expect(defaultOnlyHistory.last.effectiveFrom, 1700000000);

    final altSet2History =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: altId,
          setNumber: const Nullable(2),
        )).value;
    expect(altSet2History, hasLength(1));

    // Delete target + notFound.
    final delOk = await workoutRepository.deleteWorkoutTarget(r4.value.last.id);
    expect(delOk.isOk(), isTrue);
    final delMissing = await workoutRepository.deleteWorkoutTarget(999999);
    expect(delMissing.isErr(), isTrue);
    expect(delMissing.error.type, SingleErrorTypes.notFound);
  });

  test('upsertWorkoutTargets validates inputs and rolls back atomically on failure', () async {
    final db = await testDatabase.db;
    final strengthWorkoutId = await createWorkout(
      db,
      editorType: EditorType.basic,
    );
    final cardioWorkoutId = await createWorkout(
      db,
      editorType: EditorType.cardio,
    );
    final exId = await createStrengthExercise(db);
    final unassignedExId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: strengthWorkoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: exId,
              position: 1,
              minReps: 10,
            ),
          ],
        ),
      ],
    );
    final setExerciseId = (await workoutRepository.getWorkout(
      strengthWorkoutId,
    )).value.sets!.single.exercises!.single.id;

    // Cardio workout rejected.
    final cardioErr = await workoutRepository.upsertWorkoutTargets(
      workoutId: cardioWorkoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 50000,
        ),
      ],
    );
    expect(cardioErr.isErr(), isTrue);
    expect(cardioErr.error.type, SingleErrorTypes.invalidInput);

    // Missing workout rejected.
    final missingErr = await workoutRepository.upsertWorkoutTargets(
      workoutId: 999999,
      targets: const [],
    );
    expect(missingErr.isErr(), isTrue);
    expect(missingErr.error.type, SingleErrorTypes.notFound);

    // Batch with 1 valid entry followed by 1 invalid (unassigned exercise) rolls back atomically.
    final rollbackErr = await workoutRepository.upsertWorkoutTargets(
      workoutId: strengthWorkoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          exerciseId: unassignedExId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 1700000000,
        ),
      ],
    );
    expect(rollbackErr.isErr(), isTrue);
    expect(rollbackErr.error.type, SingleErrorTypes.invalidInput);
    expect(await db.query(WorkoutSetExerciseTarget.table), isEmpty);

    // setNumber > maxAllowedSets rejected.
    final setOverflowErr = await workoutRepository.upsertWorkoutTargets(
      workoutId: strengthWorkoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          setNumber: 3,
          targetReps: 10,
          targetWeight: 50000,
        ),
      ],
    );
    expect(setOverflowErr.isErr(), isTrue);
    expect(setOverflowErr.error.type, SingleErrorTypes.invalidInput);

    // Missing setExerciseId on history query returns notFound.
    final historyErr = await workoutRepository
        .getWorkoutSetExerciseTargetHistory(workoutSetExerciseId: 999999);
    expect(historyErr.isErr(), isTrue);
    expect(historyErr.error.type, SingleErrorTypes.notFound);
  });

  test('upsertWorkoutTargets resolves multiple timestamps in one batch using bulk-loaded cache', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: exId,
              position: 1,
              minReps: 10,
            ),
          ],
        ),
      ],
    );
    final setExerciseId = (await workoutRepository.getWorkout(workoutId))
        .value
        .sets!
        .single
        .exercises!
        .single
        .id;

    final batchResult = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700000000,
        ),
        // Same values at a later timestamp within the same batch -> no-op.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700100000,
        ),
        // Changed values at a later timestamp within the same batch -> append.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 65000,
          effectiveFrom: 1700200000,
        ),
      ],
    );
    expect(batchResult.isOk(), isTrue);
    expect(batchResult.value, hasLength(3));
    expect(batchResult.value[1].id, batchResult.value[0].id);
    expect(batchResult.value[2].id, isNot(batchResult.value[0].id));

    final history = (await workoutRepository.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: setExerciseId,
    )).value;
    expect(history, hasLength(2));
    expect(history.first.targetWeight, 65000);
    expect(history.last.targetWeight, 60000);
  });

  test(
    'upsertWorkoutTargets resolves multiple timestamps in one batch using bulk-loaded cache',
    () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 60,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                exerciseId: exId,
                position: 1,
                minReps: 10,
              ),
            ],
          ),
        ],
      );
      final setExerciseId = (await workoutRepository.getWorkout(
        workoutId,
      )).value.sets!.single.exercises!.single.id;

      final batchResult = await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
          // Same values at a later timestamp within the same batch -> no-op.
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700100000,
          ),
          // Changed values at a later timestamp within the same batch -> append.
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 65000,
            effectiveFrom: 1700200000,
          ),
        ],
      );
      expect(batchResult.isOk(), isTrue);
      expect(batchResult.value, hasLength(3));
      expect(batchResult.value[1].id, batchResult.value[0].id);
      expect(batchResult.value[2].id, isNot(batchResult.value[0].id));

      final history = (await workoutRepository
          .getWorkoutSetExerciseTargetHistory(
            workoutSetExerciseId: setExerciseId,
          )).value;
      expect(history, hasLength(2));
      expect(history.first.targetWeight, 65000);
      expect(history.last.targetWeight, 60000);
    },
  );
}
