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
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_target_store.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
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

  test('failed set insert rolls back an unpublished workout and its header', () async {
    final db = await testDatabase.db;
    final id = await createStrengthExercise(db);
    final name = uniqueName('unpublished');
    await db.execute(
      "CREATE TEMP TRIGGER fail_editor_insert BEFORE INSERT ON ${WorkoutSet.table} BEGIN SELECT RAISE(ABORT, 'editor rollback'); END",
    );
    try {
      final result = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: 0,
        creation: WorkoutInput(name: name, difficulty: Difficulty.beginner),
        inputs: [
          buildStandardSetUpsert(
            minSets: 3,
            recommendedRestSecs: 90,
            exercises: [buildSetExerciseUpsert(exerciseId: id, maxReps: 12)],
          ),
        ],
      );
      expect(result.isErr(), isTrue);
      expect(
        await db.query(Workout.table, where: 'name = ?', whereArgs: [name]),
        isEmpty,
      );
    } finally {
      await db.execute('DROP TRIGGER fail_editor_insert');
    }
  });
  test('batchUpsertWorkoutSets creates inline targets for default, per-set, alternative option, and 0g bodyweight', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    final result = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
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
        buildStandardSetUpsert(
          position: 2,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: altId,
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

  test('batchUpsertWorkoutSets in-place edit preserves targets when omitted and prunes orphans', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          maxSets: 4,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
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

    final pruneResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: setId,
          maxSets: 2,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(id: setExerciseId, exerciseId: primaryId),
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
  });

  test('batchUpsertWorkoutSets in-place edit with explicit empty targets clears existing targets', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final primaryId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final seeded = (await workoutRepository.getWorkout(workoutId)).value;
    final setId = seeded.sets!.single.id;
    final setExerciseId = seeded.sets!.single.exercises!.single.id;

    final clearResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: setId,
          exercises: [
            buildSetExerciseUpsert(
              id: setExerciseId,
              exerciseId: primaryId,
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
        buildStandardSetUpsert(
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exA,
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
        buildStandardSetUpsert(
          position: 2,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exB,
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

    final bumpResult = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: v1Set1.id,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              id: v1Set1.exercises!.single.id,
              exerciseId: exA,
            ),
          ],
        ),
        buildStandardSetUpsert(
          id: v1Set2.id,
          position: 2,
          exercises: [
            buildSetExerciseUpsert(
              id: v1Set2.exercises!.single.id,
              exerciseId: exB,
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

  test('upsertWorkoutTargets appends, updates same-timestamp, no-ops unchanged, and preserves workout.version', () async {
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
        buildStandardSetUpsert(
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              alternativeExerciseIds: [altId],
            ),
          ],
        ),
      ],
    );
    await createWorkoutRecord(db, workoutId: workoutId, version: 1);

    final workout = (await workoutRepository.getWorkout(workoutId)).value;
    final setExerciseId = workout.sets!.single.exercises!.single.id;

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

    final reloaded = (await workoutRepository.getWorkout(workoutId)).value;
    expect(reloaded.version, 1);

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

  test('getWorkoutSets(targetsAsOf:) and getWorkoutSetExerciseTargetHistory filter by timestamp, exercise, and setNumber', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final primaryId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              alternativeExerciseIds: [altId],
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
          targetReps: 12,
          targetWeight: 62500,
          effectiveFrom: 1700000000,
        ),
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

    final asOfBefore = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1699999999,
    )).value;
    expect(asOfBefore.single.exercises!.single.targets, isNull);

    final asOfEarly = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1700050000,
    )).value;
    expect(
      asOfEarly.single.exercises!.single.targets!.single.targetWeight,
      62500,
    );

    final asOfLatest = (await workoutRepository.getWorkoutSets(
      workoutId,
      targetsAsOf: 1700200000,
    )).value;
    expect(asOfLatest.single.exercises!.single.targets, hasLength(2));

    final fullHistory =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
        )).value;
    expect(fullHistory.data, hasLength(3));
    expect(fullHistory.total, 3);

    final defaultOnlyHistory =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: primaryId,
          setNumber: const Nullable(null),
        )).value;
    expect(defaultOnlyHistory.data, hasLength(2));
    expect(defaultOnlyHistory.total, 2);
    expect(defaultOnlyHistory.data.first.effectiveFrom, 1700200000);
    expect(defaultOnlyHistory.data.last.effectiveFrom, 1700000000);

    final altSet2History =
        (await workoutRepository.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          exerciseId: altId,
          setNumber: const Nullable(2),
        )).value;
    expect(altSet2History.data, hasLength(1));
    expect(altSet2History.total, 1);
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
        buildStandardSetUpsert(
          exercises: [buildSetExerciseUpsert(exerciseId: exId, minReps: 10)],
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
        buildStandardSetUpsert(
          exercises: [buildSetExerciseUpsert(exerciseId: exId, minReps: 10)],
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
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exId,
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
        buildStandardSetUpsert(
          id: v1Set.id,
          minSets: 3,
          exercises: [
            buildSetExerciseUpsert(
              id: v1Set.exercises!.single.id,
              exerciseId: exId,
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
        buildStandardSetUpsert(
          exercises: [buildSetExerciseUpsert(exerciseId: exId, minReps: 10)],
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

  test('batchUpsertWorkoutSets validates inline target scalar fields, exercise assignment, and duplicates', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final exA = await createStrengthExercise(db);
    final unassigned = await createStrengthExercise(db);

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
          buildStandardSetUpsert(
            exercises: [
              buildSetExerciseUpsert(exerciseId: exA, targets: [invalidTarget]),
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
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exA,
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
  });

  test('batchUpsertWorkoutSets handles set/exercise deletion, new set-exercise targets, and carry-forward option pruning', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final exA = await createStrengthExercise(db);
    final exB = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exA,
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
        buildStandardSetUpsert(
          position: 2,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: exB,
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

    final inPlaceRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: set1.id,
          setType: WorkoutSetType.superSet,
          exercises: [
            buildSetExerciseUpsert(
              id: set1Ex.id,
              exerciseId: exA,
              alternativeExerciseIds: [exB],
            ),
            buildSetExerciseUpsert(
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

    await createWorkoutRecord(db, workoutId: workoutId, version: 1);
    final bumpRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: afterInPlace.sets!.single.id,
          exercises: [buildSetExerciseUpsert(id: set1Ex.id, exerciseId: exA)],
        ),
      ],
    );
    expect(bumpRes.isOk(), isTrue);
    final v2 = (await workoutRepository.getWorkout(workoutId)).value;
    expect(v2.version, 2);
    final v2Targets = v2.sets!.single.exercises!.single.targets!;
    expect(v2Targets, hasLength(1));
    expect(v2Targets.single.exerciseId, exA);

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

  test('effective-dated clears end active scope without altering past history or resurrecting on version bump', () async {
    final db = await testDatabase.db;
    final exA = await createStrengthExercise(db);
    final workoutId = await createWorkout(db, editorType: EditorType.basic);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              position: 1,
              exerciseId: exA,
              minReps: 8,
              maxReps: 12,
              toMaxReps: false,
            ),
          ],
        ),
      ],
    );

    final initialWorkout = await workoutRepository.getWorkout(workoutId);
    final setExerciseId =
        initialWorkout.value.sets!.single.exercises!.single.id;

    // Save default 8 reps at t1, then 10 reps at t2, then clear at t3, plus a set-2 override at t2.
    final setupRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          targetReps: 10,
          targetWeight: 65000,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExerciseId,
          setNumber: 2,
          targetReps: 6,
          targetWeight: 75000,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExerciseId,
          effectiveFrom: 1700200000,
        ),
      ],
    );
    expect(setupRes.isOk(), isTrue);

    // Earlier workout at t2 still resolves 10 reps for default and 6 for set 2.
    final atT2 = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700150000,
    );
    expect(
      atT2.value[setExerciseId]!
          .map((t) => (t.setNumber, t.targetReps))
          .toList(),
      [(null, 10), (2, 6)],
    );

    // After t3, default is cleared (no fallback to 8!) while set-2 override stays active.
    final atT3 = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700250000,
    );
    expect(atT3.value[setExerciseId]!.single.setNumber, 2);
    expect(atT3.value[setExerciseId]!.single.targetReps, 6);

    // History preserves all 4 revisions (including the cleared entry).
    final historyRes = await workoutRepository
        .getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
        );
    expect(historyRes.value.data, hasLength(4));
    final clearRow = historyRes.value.data.firstWhere((t) => t.isCleared);

    // Deleting the clear revision in History restores the 10-rep default.
    final delClear = await workoutRepository.deleteWorkoutTarget(
      workoutId: workoutId,
      targetId: clearRow.id,
    );
    expect(delClear.isOk(), isTrue);
    final afterRestore = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700250000,
    );
    expect(afterRestore.value[setExerciseId]!.first.targetReps, 10);

    // Re-clear default (at now or earlier) and also schedule a future clear on set 2,
    // then bump version via a recorded workout.
    final now = DateUtilities.getNowUtcUnix();
    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExerciseId,
          effectiveFrom: now - 10,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExerciseId,
          setNumber: 2,
          effectiveFrom: now + 86400,
        ),
      ],
    );

    await db.insert(
      WorkoutRecord.table,
      WorkoutRecord.create(
        workoutId: workoutId,
        version: 1,
        startedAt: now - 5,
        completedAt: now - 1,
        status: ProgressStatus.completed,
      ).toMap(),
    );

    final bumpRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          id: initialWorkout.value.sets!.single.id,
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: setExerciseId,
              position: 1,
              exerciseId: exA,
              minReps: 8,
              maxReps: 12,
              toMaxReps: false,
            ),
          ],
        ),
      ],
    );
    expect(bumpRes.isOk(), isTrue);

    final v2Workout = await workoutRepository.getWorkout(workoutId);
    expect(v2Workout.value.version, 2);
    final v2SetExId = v2Workout.value.sets!.single.exercises!.single.id;

    // Cleared default must NOT resurrect on v2; set 2 stays active now and clears in future.
    final v2Now = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: now + 100,
    );
    expect(v2Now.value[v2SetExId]!.single.setNumber, 2);
    expect(v2Now.value[v2SetExId]!.single.targetReps, 6);

    final v2Future = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: now + 86500,
    );
    expect(v2Future.value[v2SetExId], isNull);
  });

  test('upsertWorkoutTargets rolls back edit and clears atomically when last item is invalid and succeeds on retry', () async {
    final db = await testDatabase.db;
    final exA = await createStrengthExercise(db);
    final workoutId = await createWorkout(db, editorType: EditorType.basic);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              position: 1,
              exerciseId: exA,
              minReps: 8,
              maxReps: 12,
              toMaxReps: false,
            ),
          ],
        ),
      ],
    );

    final workout = (await workoutRepository.getWorkout(workoutId)).value;
    final setExId = workout.sets!.single.exercises!.single.id;

    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          setNumber: 1,
          targetReps: 8,
          targetWeight: 70000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          setNumber: 2,
          targetReps: 8,
          targetWeight: 72500,
          effectiveFrom: 1700000000,
        ),
      ],
    );

    // Submit edit + two clears where the last clear has an out-of-bounds setNumber.
    final failedBatch = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 12,
          targetWeight: 62500,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExId,
          setNumber: 1,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExId,
          setNumber: 99,
          effectiveFrom: 1700100000,
        ),
      ],
    );
    expect(failedBatch.isErr(), isTrue);

    // Zero persisted changes after failure.
    final rowsAfterFail = await db.query(WorkoutSetExerciseTarget.table);
    expect(rowsAfterFail, hasLength(3));
    final activeAfterFail = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700200000,
    );
    expect(
      activeAfterFail.value[setExId]!
          .map((t) => (t.setNumber, t.targetReps, t.targetWeight))
          .toList(),
      [(null, 10, 60000), (1, 8, 70000), (2, 8, 72500)],
    );

    // Retry with corrected setNumber succeeds atomically.
    final retryBatch = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 12,
          targetWeight: 62500,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExId,
          setNumber: 1,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExId,
          setNumber: 2,
          effectiveFrom: 1700100000,
        ),
      ],
    );
    expect(retryBatch.isOk(), isTrue);

    final activeAfterRetry = await workoutRepository.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: 1700200000,
    );
    expect(activeAfterRetry.value[setExId], hasLength(1));
    expect(activeAfterRetry.value[setExId]!.single.setNumber, isNull);
    expect(activeAfterRetry.value[setExId]!.single.targetReps, 12);
    expect(activeAfterRetry.value[setExId]!.single.targetWeight, 62500);
  });

  test('upsertWorkoutTargets processes revisions chronologically per scope regardless of input order', () async {
    final db = await testDatabase.db;
    final exA = await createStrengthExercise(db);
    final workoutA = await createWorkout(db, editorType: EditorType.basic);
    final workoutB = await createWorkout(db, editorType: EditorType.basic);

    Future<int> setupWorkout(int workoutId) async {
      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            maxSets: 2,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: exA,
                minReps: 8,
                maxReps: 12,
                toMaxReps: false,
              ),
            ],
          ),
        ],
      );
      final w = (await workoutRepository.getWorkout(workoutId)).value;
      final setExId = w.sets!.single.exercises!.single.id;
      await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 8,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      return setExId;
    }

    final setExA = await setupWorkout(workoutA);
    final setExB = await setupWorkout(workoutB);

    // Reverse chronological input: [(t3, 8), (t2, 10)]
    final reverseRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutA,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExA,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: 1700200000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExA,
          targetReps: 10,
          targetWeight: 65000,
          effectiveFrom: 1700100000,
        ),
      ],
    );
    // Chronological input: [(t2, 10), (t3, 8)]
    final forwardRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutB,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExB,
          targetReps: 10,
          targetWeight: 65000,
          effectiveFrom: 1700100000,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExB,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: 1700200000,
        ),
      ],
    );

    expect(reverseRes.isOk(), isTrue);
    expect(forwardRes.isOk(), isTrue);

    // Returned IDs map back to each permutation's input positions.
    expect(reverseRes.value[0].effectiveFrom, 1700200000);
    expect(reverseRes.value[0].targetReps, 8);
    expect(reverseRes.value[0].id, greaterThan(0));
    expect(reverseRes.value[1].effectiveFrom, 1700100000);
    expect(reverseRes.value[1].targetReps, 10);
    expect(reverseRes.value[1].id, greaterThan(0));
    expect(reverseRes.value[0].id, isNot(reverseRes.value[1].id));

    expect(forwardRes.value[0].effectiveFrom, 1700100000);
    expect(forwardRes.value[1].effectiveFrom, 1700200000);

    // As-of reads match identically across t1, t2, t3.
    for (final (ts, expectedReps) in [
      (1700050000, 8),
      (1700150000, 10),
      (1700250000, 8),
    ]) {
      final aAtTs = await workoutRepository.getActiveWorkoutTargets(
        workoutId: workoutA,
        targetsAsOf: ts,
      );
      final bAtTs = await workoutRepository.getActiveWorkoutTargets(
        workoutId: workoutB,
        targetsAsOf: ts,
      );
      expect(aAtTs.value[setExA]!.single.targetReps, expectedReps);
      expect(bAtTs.value[setExB]!.single.targetReps, expectedReps);
    }
  });

  test('loadActiveVersionTargets and loadFutureVersionTargets return ServiceError results on decode failure and propagate through getWorkout', () async {
    final db = await testDatabase.db;
    final exId = await createStrengthExercise(db);
    final workoutId = await createWorkout(db, editorType: EditorType.basic);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        WorkoutSetUpsertInput(
          setType: WorkoutSetType.standard,
          minSets: 2,
          maxSets: 2,
          recommendedRestSecs: 90,
          position: 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              position: 1,
              exerciseId: exId,
              minReps: 8,
              maxReps: 12,
              toMaxReps: false,
            ),
          ],
        ),
      ],
    );
    final seeded = (await workoutRepository.getWorkout(workoutId)).value;
    final setExId = seeded.sets!.single.exercises!.single.id;
    final now = DateUtilities.getNowUtcUnix();

    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: now - 100,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 12,
          targetWeight: 65000,
          effectiveFrom: now + 1000,
        ),
      ],
    );

    final helper = DatabaseHelper();
    final throwingTargetDao = Dao<WorkoutSetExerciseTarget>(
      databaseHelper: helper,
      tableName: WorkoutSetExerciseTarget.table,
      fromMap: (_) => throw const FormatException('corrupt target row'),
    );
    final failingStore = WorkoutTargetStore(
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      setDao: Dao<WorkoutSet>(
        databaseHelper: helper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      ),
      setExerciseDao: Dao<WorkoutSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      ),
      setExerciseOptionDao: Dao<WorkoutSetExerciseOption>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseOption.table,
        fromMap: WorkoutSetExerciseOption.fromMap,
      ),
      setExerciseTargetDao: throwingTargetDao,
      logger: Logger('TestTargetStore'),
    );

    final activeRes = await failingStore.loadActiveVersionTargets(
      workoutId: workoutId,
      workoutVersion: 1,
      effectiveAtOrBefore: now,
      failureType: SingleErrorTypes.operationFailure,
    );
    expect(activeRes.isErr(), isTrue);
    expect(activeRes.error.type, SingleErrorTypes.operationFailure);

    final futureRes = await failingStore.loadFutureVersionTargets(
      workoutId: workoutId,
      workoutVersion: 1,
      effectiveAfter: now,
      failureType: OperationErrorTypes.operationFailure,
    );
    expect(futureRes.isErr(), isTrue);
    expect(futureRes.error.type, OperationErrorTypes.operationFailure);

    final failingRepo = WorkoutRepository(
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      setDao: Dao<WorkoutSet>(
        databaseHelper: helper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      ),
      setExerciseDao: Dao<WorkoutSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      ),
      setExerciseOptionDao: Dao<WorkoutSetExerciseOption>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseOption.table,
        fromMap: WorkoutSetExerciseOption.fromMap,
      ),
      setExerciseTargetDao: throwingTargetDao,
      cardioSetDao: Dao<WorkoutCardioSet>(
        databaseHelper: helper,
        tableName: WorkoutCardioSet.table,
        fromMap: WorkoutCardioSet.fromMap,
      ),
      cardioSetExerciseDao: Dao<WorkoutCardioSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetExercise.table,
        fromMap: WorkoutCardioSetExercise.fromMap,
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
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
    );

    final getWorkoutRes = await failingRepo.getWorkout(workoutId);
    expect(getWorkoutRes.isErr(), isTrue);
    expect(getWorkoutRes.error.type, SingleErrorTypes.operationFailure);
  });

  test('batchUpsertWorkoutSets in-place with replacePrimaryTargetsOnly preserves active and future option revisions and prunes removed options/sets', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final keptOptId = await createStrengthExercise(db);
    final removedOptId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          maxSets: 4,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              alternativeExerciseIds: [keptOptId, removedOptId],
              targets: [
                const WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 80000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: keptOptId,
                  targetReps: 10,
                  targetWeight: 60000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: keptOptId,
                  setNumber: 4,
                  targetReps: 8,
                  targetWeight: 70000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: removedOptId,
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

    final seeded = (await workoutRepository.getWorkout(workoutId)).value;
    final setId = seeded.sets!.single.id;
    final setExId = seeded.sets!.single.exercises!.single.id;

    // Schedule a future target revision on keptOptId.
    final futureTs = DateUtilities.getNowUtcUnix() + 86400;
    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: keptOptId,
          targetReps: 8,
          targetWeight: 65000,
          effectiveFrom: futureTs,
        ),
      ],
    );

    // Edit primary target in-place, shrink maxSets to 2, and drop removedOptId.
    final updateRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: setId,
          minSets: 2,
          maxSets: 2,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              id: setExId,
              exerciseId: primaryId,
              alternativeExerciseIds: [keptOptId],
              replacePrimaryTargetsOnly: true,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 10,
                  targetWeight: 85000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(updateRes.isOk(), isTrue);

    final nowLoaded = (await workoutRepository.getWorkout(workoutId)).value;
    final nowTargets = nowLoaded.sets!.single.exercises!.single.targets!;
    expect(nowTargets, hasLength(2));
    expect(
      nowTargets.singleWhere((t) => t.exerciseId == primaryId).targetWeight,
      85000,
    );
    expect(
      nowTargets.singleWhere((t) => t.exerciseId == keptOptId).targetWeight,
      60000,
    );

    // Future scheduled option revision survived, while set 4 and removedOptId were pruned.
    final futureLoaded = (await workoutRepository.getWorkout(
      workoutId,
      targetsAsOf: futureTs,
    )).value;
    final futureTargets = futureLoaded.sets!.single.exercises!.single.targets!;
    expect(futureTargets, hasLength(2));
    expect(
      futureTargets.singleWhere((t) => t.exerciseId == keptOptId).targetWeight,
      65000,
    );
  });

  test('batchUpsertWorkoutSets version bump with replacePrimaryTargetsOnly carries forward active and future option revisions onto v2', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final optId = await createStrengthExercise(db);

    await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              alternativeExerciseIds: [optId],
              targets: [
                const WorkoutSetExerciseTargetInput(
                  targetReps: 5,
                  targetWeight: 100000,
                  effectiveFrom: 1700000000,
                ),
                WorkoutSetExerciseTargetInput(
                  exerciseId: optId,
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

    final v1 = (await workoutRepository.getWorkout(workoutId)).value;
    final setId = v1.sets!.single.id;
    final setExId = v1.sets!.single.exercises!.single.id;
    final futureTs = DateUtilities.getNowUtcUnix() + 86400;
    await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: optId,
          targetReps: 6,
          targetWeight: 75000,
          effectiveFrom: futureTs,
        ),
      ],
    );

    // Record on v1 forces batchUpsertWorkoutSets to bump to v2.
    await createWorkoutRecord(db, workoutId: workoutId, version: 1);

    final bumpRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          id: setId,
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            buildSetExerciseUpsert(
              id: setExId,
              exerciseId: primaryId,
              alternativeExerciseIds: [optId],
              replacePrimaryTargetsOnly: true,
              targets: const [
                WorkoutSetExerciseTargetInput(
                  targetReps: 5,
                  targetWeight: 110000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(bumpRes.isOk(), isTrue);

    final v2Now = (await workoutRepository.getWorkout(workoutId)).value;
    expect(v2Now.version, 2);
    final v2Targets = v2Now.sets!.single.exercises!.single.targets!;
    expect(
      v2Targets.singleWhere((t) => t.exerciseId == primaryId).targetWeight,
      110000,
    );
    expect(
      v2Targets.singleWhere((t) => t.exerciseId == optId).targetWeight,
      70000,
    );

    final v2Future = (await workoutRepository.getWorkout(
      workoutId,
      targetsAsOf: futureTs,
    )).value;
    expect(
      v2Future.sets!.single.exercises!.single.targets!
          .singleWhere((t) => t.exerciseId == optId)
          .targetWeight,
      75000,
    );
  });

  test('batchUpsertWorkoutSets rejects non-primary exerciseId in targets when replacePrimaryTargetsOnly is true', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.advanced);
    final primaryId = await createStrengthExercise(db);
    final optId = await createStrengthExercise(db);

    final res = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [
            buildSetExerciseUpsert(
              exerciseId: primaryId,
              alternativeExerciseIds: [optId],
              replacePrimaryTargetsOnly: true,
              targets: [
                WorkoutSetExerciseTargetInput(
                  exerciseId: optId,
                  targetReps: 10,
                  targetWeight: 50000,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(res.isErr(), isTrue);
    expect(res.error.type, SingleErrorTypes.invalidInput);
  });

  test('rejects effectiveFrom above DateUtilities.maxUnixSeconds in inline sets and upsertWorkoutTargets', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, editorType: EditorType.basic);
    final exId = await createStrengthExercise(db);

    for (final invalidTs in [9000000000000, DateUtilities.maxUnixSeconds + 1]) {
      final inlineRes = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          buildStandardSetUpsert(
            exercises: [
              buildSetExerciseUpsert(
                exerciseId: exId,
                targets: [
                  WorkoutSetExerciseTargetInput(
                    targetReps: 10,
                    targetWeight: 50000,
                    effectiveFrom: invalidTs,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      expect(inlineRes.isErr(), isTrue);
      expect(inlineRes.error.type, SingleErrorTypes.invalidInput);
    }

    final createRes = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: workoutId,
      inputs: [
        buildStandardSetUpsert(
          exercises: [buildSetExerciseUpsert(exerciseId: exId)],
        ),
      ],
    );
    expect(createRes.isOk(), isTrue);
    final loadedWorkout = (await workoutRepository.getWorkout(workoutId)).value;
    final setExId = loadedWorkout.sets!.single.exercises!.single.id;

    for (final invalidTs in [9000000000000, DateUtilities.maxUnixSeconds + 1]) {
      final upsertRes = await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 10,
            targetWeight: 50000,
            effectiveFrom: invalidTs,
          ),
        ],
      );
      expect(upsertRes.isErr(), isTrue);
      expect(upsertRes.error.type, SingleErrorTypes.invalidInput);
    }

    final maxBoundaryRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: DateUtilities.maxUnixSeconds,
        ),
      ],
    );
    expect(maxBoundaryRes.isOk(), isTrue);
  });

  test(
    'atomic creation rejects duplicate workout name as invalidInput',
    () async {
      final db = await testDatabase.db;
      final exId = await createStrengthExercise(db);
      await createTestWorkout(db, name: 'Existing Atomic Workout');

      final dupRes = await workoutRepository.batchUpsertWorkoutSets(
        creation: const WorkoutInput(
          name: 'Existing Atomic Workout',
          difficulty: Difficulty.beginner,
          editorType: EditorType.basic,
        ),
        workoutId: 0,
        inputs: [
          buildStandardSetUpsert(
            exercises: [buildSetExerciseUpsert(exerciseId: exId)],
          ),
        ],
      );
      expect(dupRes.isErr(), isTrue);
      expect(dupRes.error.type, SingleErrorTypes.invalidInput);
    },
  );
}
