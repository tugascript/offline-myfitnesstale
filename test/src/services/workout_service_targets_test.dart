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
import '../../support/workout_test_fixtures.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutRepository = WorkoutRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createStrengthExercise(Database db) =>
      createTestStrengthExercise(db, name: uniqueName('strength'));

  Future<int> createWorkout(
    Database db, {
    EditorType editorType = EditorType.basic,
    CreatedBy createdBy = CreatedBy.user,
  }) => createTestWorkout(
    db,
    name: uniqueName('workout'),
    editorType: editorType,
    createdBy: createdBy,
  );

  Future<int> createWorkoutRecord(
    Database db, {
    required int workoutId,
    required int version,
    int startedAt = 1700000000,
  }) => createTestWorkoutRecord(
    db,
    workoutId: workoutId,
    version: version,
    startedAt: startedAt,
  );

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
        )).value.data;
    expect(fullHistory, hasLength(3));

    final defaultOnlyHistory =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: primaryId,
          setNumber: const Nullable(null),
        )).value.data;
    expect(defaultOnlyHistory, hasLength(2));
    expect(defaultOnlyHistory.first.effectiveFrom, 1700200000);
    expect(defaultOnlyHistory.last.effectiveFrom, 1700000000);

    final altSet2History =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: altId,
          setNumber: const Nullable(2),
        )).value.data;
    expect(altSet2History, hasLength(1));

    // Delete target + notFound.
    final delOk = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutId,
      targetId: r4.value.last.id,
    );
    expect(delOk.isOk(), isTrue);
    final delMissing = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutId,
      targetId: 999999,
    );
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
    )).value.data;
    expect(history, hasLength(2));
    expect(history.first.targetWeight, 65000);
    expect(history.last.targetWeight, 60000);
  });

  test('deleteWorkoutTarget rejects historical workout versions and cross-workout targets', () async {
    final db = await testDatabase.db;
    final workoutA = await createWorkout(db, editorType: EditorType.basic);
    final workoutB = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutA,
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
              minReps: 8,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 8,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final v1Workout = (await workoutRepository.getWorkout(workoutA)).value;
    final v1Set = v1Workout.sets!.single;
    final v1TargetId = v1Set.exercises!.single.targets!.single.id;

    // Cross-workout delete fails.
    final wrongWorkout = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutB,
      targetId: v1TargetId,
    );
    expect(wrongWorkout.isErr(), isTrue);
    expect(wrongWorkout.error.type, SingleErrorTypes.invalidInput);

    // Record workout v1 and bump to v2.
    await createWorkoutRecord(db, workoutId: workoutA, version: 1);
    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutA,
      inputs: [
        WorkoutSetUpsertInput(
          id: v1Set.id,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: v1Set.exercises!.single.id,
              exerciseId: exId,
              position: 1,
              minReps: 8,
            ),
          ],
        ),
      ],
    );

    // Deleting v1 frozen target after bump to v2 fails.
    final historicalDelete = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutA,
      targetId: v1TargetId,
    );
    expect(historicalDelete.isErr(), isTrue);
    expect(historicalDelete.error.type, SingleErrorTypes.invalidInput);

    // v1 snapshot remains intact.
    final v1Reloaded = (await workoutRepository.getWorkout(
      workoutA,
      version: 1,
    )).value;
    expect(
      v1Reloaded.sets!.single.exercises!.single.targets!.single.id,
      v1TargetId,
    );
  });

  test(
    'createWorkouts resolves only active (<= now) targets on returned DTOs',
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
      final exerciseDto = ExerciseDto.fromModel(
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
      final futureTs = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;

      final created = await workoutRepository.createWorkouts([
        WorkoutRegistrationInput(
          name: uniqueName('active-resolve'),
          description: 'Seed workout',
          difficulty: Difficulty.intermediate,
          sets: [
            WorkoutSetRegistrationInput(
              setType: WorkoutSetType.standard,
              minSets: 2,
              recommendedRestSecs: 60,
              exercises: [
                WorkoutSetExerciseRegistrationInput(
                  exercise: exerciseDto,
                  minReps: 8,
                  targets: [
                    const WorkoutSetExerciseTargetInput(
                      targetReps: 10,
                      targetWeight: 60000,
                      effectiveFrom: 1700000000,
                    ),
                    const WorkoutSetExerciseTargetInput(
                      targetReps: 8,
                      targetWeight: 70000,
                      effectiveFrom: 1700100000,
                    ),
                    WorkoutSetExerciseTargetInput(
                      targetReps: 6,
                      targetWeight: 80000,
                      effectiveFrom: futureTs,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ]);
      expect(created.isOk(), isTrue);
      final createdTargets =
          created.value.single.sets!.single.exercises!.single.targets!;
      expect(createdTargets, hasLength(1));
      expect(createdTargets.single.targetWeight, 70000);
      expect(createdTargets.single.effectiveFrom, 1700100000);

      final loaded = (await workoutRepository.getWorkout(
        created.value.single.id,
      )).value;
      expect(loaded.sets!.single.exercises!.single.targets, createdTargets);
    },
  );

  test('getWorkoutSetExerciseTargetHistory supports pagination and getActiveWorkoutTargets returns active map', () async {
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

    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 55000,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700200000,
        ),
      ],
    );

    final page1 = await workoutRepository.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: setExerciseId,
      limit: 2,
      offset: 0,
    );
    expect(page1.isOk(), isTrue);
    expect(page1.value.data.map((t) => t.targetWeight).toList(), [
      60000,
      55000,
    ]);
    expect(page1.value.total, 3);

    final page2 = await workoutRepository.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: setExerciseId,
      limit: 2,
      offset: 2,
    );
    expect(page2.isOk(), isTrue);
    expect(page2.value.data.map((t) => t.targetWeight).toList(), [50000]);
    expect(page2.value.total, 3);

    final badLimit = await workoutRepository.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: setExerciseId,
      limit: 0,
    );
    expect(badLimit.isErr(), isTrue);
    expect(badLimit.error.type, SingleErrorTypes.invalidInput);

    final badOffset = await workoutRepository
        .getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          offset: -1,
        );
    expect(badOffset.isErr(), isTrue);
    expect(badOffset.error.type, SingleErrorTypes.invalidInput);

    final activeAtMid = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700150000,
    );
    expect(activeAtMid.isOk(), isTrue);
    expect(activeAtMid.value[setExerciseId]!.single.targetWeight, 55000);
  });

  test('batchUpsertWorkoutSets validates inline targets, handles deletions/additions, and prunes incompatible carry-forward targets', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final exA = await createStrengthExercise(db);
    final exB = await createStrengthExercise(db);
    final unassigned = await createStrengthExercise(db);

    // Inline validation failures.
    for (final invalidTarget in [
      const WorkoutSetExerciseTargetInput(
        setNumber: 0,
        targetReps: 8,
        targetWeight: 50000,
      ),
      const WorkoutSetExerciseTargetInput(
        setNumber: 3,
        targetReps: 8,
        targetWeight: 50000,
      ),
      const WorkoutSetExerciseTargetInput(targetReps: 0, targetWeight: 50000),
      const WorkoutSetExerciseTargetInput(targetReps: 8, targetWeight: -1),
      const WorkoutSetExerciseTargetInput(
        targetReps: 8,
        targetWeight: 50000,
        effectiveFrom: -1,
      ),
      WorkoutSetExerciseTargetInput(
        exerciseId: unassigned,
        targetReps: 8,
        targetWeight: 50000,
      ),
    ]) {
      final res = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 60,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                exerciseId: exA,
                position: 1,
                minReps: 8,
                targets: [invalidTarget],
              ),
            ],
          ),
        ],
      );
      expect(res.isErr(), isTrue);
      expect(res.error.type, SingleErrorTypes.invalidInput);
    }

    final dupInline = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              exerciseId: exA,
              position: 1,
              minReps: 8,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 8,
                  targetWeight: 50000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 55000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(dupInline.isErr(), isTrue);
    expect(dupInline.error.type, SingleErrorTypes.invalidInput);

    // Seed two sets; set 1 has exA with alt exB and targets on both.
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
              exerciseId: exA,
              position: 1,
              minReps: 8,
              alternativeExerciseIds: [exB],
              targets: [
                const WorkoutSetExerciseTargetInput(
                  targetReps: 8,
                  targetWeight: 80000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: exB,
                  targetReps: 10,
                  targetWeight: 35000,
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
                  targetWeight: 30000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final seeded = (await workoutRepository.getWorkout(workoutId)).value;
    final set1 = seeded.sets![0];
    final set1Ex = set1.exercises!.single;

    // In-place: delete set 2, add new set-exercise with inline targets to set 1.
    final inPlaceRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: set1.id,
          setType: WorkoutSetType.superSet,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: set1Ex.id,
              exerciseId: exA,
              position: 1,
              minReps: 8,
              alternativeExerciseIds: [exB],
            ),
            WorkoutSetExerciseUpsertInput(
              exerciseId: exB,
              position: 2,
              minReps: 12,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 12,
                  targetWeight: 40000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(inPlaceRes.isOk(), isTrue);
    final afterInPlace = (await workoutRepository.getWorkout(workoutId)).value;
    expect(afterInPlace.sets, hasLength(1));
    expect(afterInPlace.sets!.single.exercises, hasLength(2));
    expect(
      afterInPlace.sets!.single.exercises![1].targets!.single.targetWeight,
      40000,
    );

    // Record v1, then bump to v2 removing exB from set1Ex.alternativeExerciseIds.
    await createWorkoutRecord(db, workoutId: workoutId, version: 1);
    final bumpRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: afterInPlace.sets!.single.id,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: set1Ex.id,
              exerciseId: exA,
              position: 1,
              minReps: 8,
            ),
          ],
        ),
      ],
    );
    expect(bumpRes.isOk(), isTrue);
    final v2 = (await workoutRepository.getWorkout(workoutId)).value;
    expect(v2.version, 2);
    final v2Targets = v2.sets!.single.exercises!.single.targets!;
    expect(v2Targets, hasLength(1));
    expect(v2Targets.single.exerciseId, exA);

    // Upserting against v1 setExerciseId fails, and duplicate batch keys fail.
    final v1RefReject = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: set1Ex.id,
          targetReps: 8,
          targetWeight: 82500,
        ),
      ],
    );
    expect(v1RefReject.isErr(), isTrue);
    expect(v1RefReject.error.type, SingleErrorTypes.invalidInput);

    final v2SetExId = v2.sets!.single.exercises!.single.id;
    final dupBatch = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v2SetExId,
          targetReps: 8,
          targetWeight: 82500,
          effectiveFrom: 1700300000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v2SetExId,
          targetReps: 9,
          targetWeight: 85000,
          effectiveFrom: 1700300000,
        ),
      ],
    );
    expect(dupBatch.isErr(), isTrue);
    expect(dupBatch.error.type, SingleErrorTypes.invalidInput);
  });

  test('version bump carries forward {latest <= now} U {all > now} and drops superseded past revisions', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);
    final futureT1 = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
    final futureT2 = futureT1 + 86400;

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [buildSetExerciseUpsert(exerciseId: exId)],
        ),
      ],
    );
    final v1Set = (await workoutRepository.getWorkout(workoutId))
        .value
        .sets!
        .single;
    final v1SetExId = v1Set.exercises!.single.id;

    // Seed two past revisions (t1 < t2 <= now) and two future revisions (futureT1 < futureT2).
    final upsertRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v1SetExId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v1SetExId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v1SetExId,
          targetReps: 8,
          targetWeight: 70000,
          effectiveFrom: futureT1,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: v1SetExId,
          targetReps: 6,
          targetWeight: 80000,
          effectiveFrom: futureT2,
        ),
      ],
    );
    expect(upsertRes.isOk(), isTrue);

    await createWorkoutRecord(db, workoutId: workoutId, version: 1);
    final bumpRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: v1Set.id,
          minSets: 3,
          exercises: [buildSetExerciseUpsert(id: v1SetExId, exerciseId: exId)],
        ),
      ],
    );
    expect(bumpRes.isOk(), isTrue);

    final v2 = (await workoutRepository.getWorkout(workoutId)).value;
    expect(v2.version, 2);
    final v2SetExId = v2.sets!.single.exercises!.single.id;
    final v2History =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: v2SetExId,
        )).value.data;
    // Superseded 50kg row dropped; latest <= now (60kg) + both future rows (70kg, 80kg) carried.
    expect(v2History.map((t) => t.targetWeight).toList(), [
      80000,
      70000,
      60000,
    ]);
  });

  test('in-place minSets/maxSets shrink with targets: null prunes out-of-range setNumber targets including future ones', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);
    final futureTs = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          maxSets: 3,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exId,
              targets: [
                const WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 60000,
                  effectiveFrom: 1700000000,
                ),
                const WorkoutSetExerciseTargetInput(
                  setNumber: 2,
                  targetReps: 8,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  setNumber: 3,
                  targetReps: 6,
                  targetWeight: 80000,
                  effectiveFrom: futureTs,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final seeded = (await workoutRepository.getWorkout(workoutId)).value;
    final set1 = seeded.sets!.single;
    final setEx1 = set1.exercises!.single;

    // Shrink maxSets/minSets from 3 to 2 with targets: null.
    final shrinkRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: set1.id,
          minSets: 2,
          maxSets: 2,
          exercises: [buildSetExerciseUpsert(id: setEx1.id, exerciseId: exId)],
        ),
      ],
    );
    expect(shrinkRes.isOk(), isTrue);

    final history = (await workoutRepository.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: setEx1.id,
    )).value.data;
    expect(history.map((t) => t.setNumber).toList(), [2, null]);
  });

  test('upsertWorkoutTargets and deleteWorkoutTarget allow retroactive edits on current version (reflected by targetsAsOf) and check ownership before workout lookup', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exId,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 60000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final setExId = (await workoutRepository.getWorkout(workoutId))
        .value
        .sets!
        .single
        .exercises!
        .single
        .id;

    // Record a past session on v1 at startedAt = 1700050000.
    await createWorkoutRecord(
      db,
      workoutId: workoutId,
      version: 1,
      startedAt: 1700050000,
    );

    // Retroactive upsert on current v1 updates what targetsAsOf: 1700050000 resolves.
    final retroRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 9,
          targetWeight: 62500,
          effectiveFrom: 1700025000,
        ),
      ],
    );
    expect(retroRes.isOk(), isTrue);
    final atSession = (await workoutRepository.getWorkout(
      workoutId,
      targetsAsOf: 1700050000,
    )).value;
    expect(
      atSession.sets!.single.exercises!.single.targets!.single.targetWeight,
      62500,
    );

    // Mismatched non-existent workoutId returns invalidInput (ownership checked before workout lookup).
    final badOwner = await workoutRepository.deleteWorkoutTarget(
      workoutId: 999999,
      targetId: retroRes.value.single.id,
    );
    expect(badOwner.isErr(), isTrue);
    expect(badOwner.error.type, SingleErrorTypes.invalidInput);

    // Deleting the observed current-version row falls back to the 60kg baseline.
    final delObserved = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutId,
      targetId: retroRes.value.single.id,
    );
    expect(delObserved.isOk(), isTrue);
    final afterDelete = (await workoutRepository.getWorkout(
      workoutId,
      targetsAsOf: 1700050000,
    )).value;
    expect(
      afterDelete.sets!.single.exercises!.single.targets!.single.targetWeight,
      60000,
    );
  });

  test('upsertWorkoutTargets handles > 5 multi-scope mixed-timestamp batch via unified selectManyInChunks load', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 6,
          maxSets: 6,
          exercises: [buildSetExerciseUpsert(exerciseId: exId)],
        ),
      ],
    );
    final setExId = (await workoutRepository.getWorkout(workoutId))
        .value
        .sets!
        .single
        .exercises!
        .single
        .id;

    // Seed 3 scopes first.
    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        for (int s = 1; s <= 3; s++)
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            setNumber: s,
            targetReps: 10,
            targetWeight: 50000 + s * 2500,
            effectiveFrom: 1700000000,
          ),
      ],
    );

    // Batch 7 entries (> 5) mixing same-ts update, unchanged no-op, new append, and new scopes.
    final batchRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        // Set 1: same ts, changed -> update
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          setNumber: 1,
          targetReps: 10,
          targetWeight: 55000,
          effectiveFrom: 1700000000,
        ),
        // Set 2: later ts, unchanged -> no-op
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          setNumber: 2,
          targetReps: 10,
          targetWeight: 55000,
          effectiveFrom: 1700100000,
        ),
        // Set 3: later ts, changed -> append
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          setNumber: 3,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: 1700100000,
        ),
        for (int s = 4; s <= 6; s++)
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            setNumber: s,
            targetReps: 8,
            targetWeight: 60000 + s * 2500,
            effectiveFrom: 1700200000,
          ),
        // Default scope
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 1700200000,
        ),
      ],
    );
    expect(batchRes.isOk(), isTrue);
    expect(batchRes.value, hasLength(7));
    expect(batchRes.value[0].targetWeight, 55000);
    expect(batchRes.value[1].effectiveFrom, 1700000000);
    expect(batchRes.value[2].effectiveFrom, 1700100000);
  });
}
