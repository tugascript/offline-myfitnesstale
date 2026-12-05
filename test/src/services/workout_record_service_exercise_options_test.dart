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

import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutRepository = WorkoutRepository.create();
  final workoutRecordRepository = WorkoutRecordRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  const difficulty = WorkoutSetExerciseDifficulty(
    value: 2,
    type: WorkoutSetExerciseDifficultyType.rir,
  );

  Future<int> createStrengthExercise(
    Database db, {
    required String name,
    MuscleGroup muscleGroup = MuscleGroup.push,
    Set<Muscle> primary = const {Muscle.chest},
    Set<Muscle> secondary = const {Muscle.triceps},
  }) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName(name),
        type: ExerciseType.strength,
        difficulty: Difficulty.beginner,
      ),
      details: StrengthExerciseDetails(
        muscleGroup: muscleGroup,
        muscles: TargetMuscles(primary: primary, secondary: secondary),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  Future<int> createCardioExercise(Database db) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName('Rowing'),
        type: ExerciseType.cardio,
        difficulty: Difficulty.beginner,
      ),
      details: const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'm',
      ),
    );
  }

  Future<Set<MuscleGroup>> readPersistedMuscleGroups(
    Database db,
    int workoutRecordId,
  ) async {
    final rows = await db.query(
      WorkoutRecord.table,
      where: '${WorkoutRecordColumns.id.value} = ?',
      whereArgs: [workoutRecordId],
    );
    expect(rows, hasLength(1));
    return WorkoutRecord.fromMap(rows.first).muscleGroups;
  }

  Future<
    ({
      WorkoutDto workout,
      int primaryId,
      int optionId,
      int unrelatedId,
      int cardioId,
    })
  >
  createWorkoutWithOptions(Database db) async {
    final primaryId = await createStrengthExercise(
      db,
      name: 'Barbell Bench Press',
      muscleGroup: MuscleGroup.push,
      primary: const {Muscle.chest},
      secondary: const {Muscle.triceps},
    );
    final optionId = await createStrengthExercise(
      db,
      name: 'Dumbbell Incline Press',
      muscleGroup: MuscleGroup.pull,
      primary: const {Muscle.frontDelts},
      secondary: const {Muscle.chest},
    );
    final unrelatedId = await createStrengthExercise(
      db,
      name: 'Barbell Squat',
      muscleGroup: MuscleGroup.legs,
      primary: const {Muscle.quadriceps},
      secondary: const {Muscle.glutes},
    );
    final cardioId = await createCardioExercise(db);

    final created = await workoutRepository.createWorkout(
      WorkoutInput(
        name: uniqueName('Push Workout'),
        difficulty: Difficulty.intermediate,
        isFavorite: false,
        editorType: EditorType.advanced,
      ),
    );
    expect(created.isOk(), isTrue);

    final upserted = await workoutRepository.batchUpsertWorkoutSets(
      workoutId: created.value.id,
      inputs: [
        WorkoutSetUpsertInput(
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 90,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              position: 1,
              exerciseId: primaryId,
              minReps: 8,
              maxReps: 10,
              alternativeExerciseIds: [optionId],
            ),
          ],
        ),
      ],
    );
    expect(upserted.isOk(), isTrue);

    final loaded = await workoutRepository.getWorkout(created.value.id);
    expect(loaded.isOk(), isTrue);

    return (
      workout: loaded.value,
      primaryId: primaryId,
      optionId: optionId,
      unrelatedId: unrelatedId,
      cardioId: cardioId,
    );
  }

  setUpAll(() => testDatabase.initialize());

  setUp(() => testDatabase.clearWorkoutTables());

  tearDownAll(() => testDatabase.destroy());

  group('WorkoutRecordRepository strength exercise option validation', () {
    test('upsertWorkoutSetExerciseRecord accepts configured option, enforces set-group consistency, and rejects invalid exercises', () async {
      final db = await testDatabase.db;
      final fixture = await createWorkoutWithOptions(db);
      final setDto = fixture.workout.sets!.first;
      final setExerciseDto = setDto.exercises!.first;
      final startedAt = DateTime(2026, 5, 1, 9, 0);

      final recordResult = await workoutRecordRepository
          .getOrCreateWorkoutRecord(
            WorkoutRecordInput(
              workoutId: fixture.workout.id,
              startedAt: startedAt,
            ),
          );
      expect(recordResult.isOk(), isTrue);
      final workoutRecordId = recordResult.value.id;

      final set1Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 1,
          startedAt: startedAt,
        ),
      );
      expect(set1Result.isOk(), isTrue);

      // Reject unconfigured strength exercise
      final invalidOptionResult = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.unrelatedId,
              position: 1,
              reps: 8,
              weight: 60000,
              difficulty: difficulty,
            ),
          );
      expect(invalidOptionResult.isErr(), isTrue);
      expect(invalidOptionResult.error.type, OperationErrorTypes.invalidInput);

      // Reject cardio exercise
      final cardioResult = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.cardioId,
              position: 1,
              reps: 8,
              weight: 60000,
              difficulty: difficulty,
            ),
          );
      expect(cardioResult.isErr(), isTrue);
      expect(cardioResult.error.type, OperationErrorTypes.invalidInput);

      // Accept configured option on Set 1
      final set1ExerciseResult = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.optionId,
              position: 1,
              reps: 8,
              weight: 50000,
              difficulty: difficulty,
            ),
          );
      expect(set1ExerciseResult.isOk(), isTrue);
      expect(set1ExerciseResult.value.exerciseId, fixture.optionId);

      final set2Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 2,
          startedAt: startedAt.add(const Duration(minutes: 2)),
        ),
      );
      expect(set2Result.isOk(), isTrue);

      // Reject switching back to primary on Set 2 when Set 1 used option
      final mismatchSet2 = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set2Result.value.id,
              exerciseId: fixture.primaryId,
              position: 1,
              reps: 8,
              weight: 50000,
              difficulty: difficulty,
            ),
          );
      expect(mismatchSet2.isErr(), isTrue);
      expect(mismatchSet2.error.type, OperationErrorTypes.invalidInput);

      // Accept same option on Set 2
      final validSet2 = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set2Result.value.id,
              exerciseId: fixture.optionId,
              position: 1,
              reps: 10,
              weight: 50000,
              difficulty: difficulty,
            ),
          );
      expect(validSet2.isOk(), isTrue);
      expect(validSet2.value.exerciseId, fixture.optionId);

      final hydrated = await workoutRecordRepository.getWorkoutRecord(
        workoutRecordId,
      );
      expect(hydrated.isOk(), isTrue);
      expect(await readPersistedMuscleGroups(db, workoutRecordId), {
        MuscleGroup.pull,
      });
      expect(hydrated.value.muscles.primary, {Muscle.frontDelts});
      expect(hydrated.value.muscles.secondary, {Muscle.chest});
    });

    test('upsertWorkoutSetExerciseRecord recomputes workout muscles when updating an existing set exerciseId', () async {
      final db = await testDatabase.db;
      final fixture = await createWorkoutWithOptions(db);
      final setDto = fixture.workout.sets!.first;
      final setExerciseDto = setDto.exercises!.first;
      final startedAt = DateTime(2026, 5, 2, 10, 0);

      final recordResult = await workoutRecordRepository
          .getOrCreateWorkoutRecord(
            WorkoutRecordInput(
              workoutId: fixture.workout.id,
              startedAt: startedAt,
            ),
          );
      final workoutRecordId = recordResult.value.id;

      final set1Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 1,
          startedAt: startedAt,
        ),
      );

      // Log primary exercise first
      final initial = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.primaryId,
              position: 1,
              reps: 8,
              weight: 60000,
              difficulty: difficulty,
            ),
          );
      expect(initial.isOk(), isTrue);

      var hydrated = await workoutRecordRepository.getWorkoutRecord(
        workoutRecordId,
      );
      expect(await readPersistedMuscleGroups(db, workoutRecordId), {
        MuscleGroup.push,
      });
      expect(hydrated.value.muscles.primary, {Muscle.chest});

      // Update same Set 1 row to configured option -> muscles must recompute
      final updated = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.optionId,
              position: 1,
              reps: 8,
              weight: 60000,
              difficulty: difficulty,
            ),
          );
      expect(updated.isOk(), isTrue);

      hydrated = await workoutRecordRepository.getWorkoutRecord(
        workoutRecordId,
      );
      expect(await readPersistedMuscleGroups(db, workoutRecordId), {
        MuscleGroup.pull,
      });
      expect(hydrated.value.muscles.primary, {Muscle.frontDelts});
      expect(hydrated.value.muscles.secondary, {Muscle.chest});
    });

    test('upsertWorkoutSetExerciseRecord rejects conflicting exerciseId at a different position in the same set record', () async {
      final db = await testDatabase.db;
      final fixture = await createWorkoutWithOptions(db);
      final setDto = fixture.workout.sets!.first;
      final setExerciseDto = setDto.exercises!.first;
      final startedAt = DateTime(2026, 5, 2, 11, 0);

      final recordResult = await workoutRecordRepository
          .getOrCreateWorkoutRecord(
            WorkoutRecordInput(
              workoutId: fixture.workout.id,
              startedAt: startedAt,
            ),
          );
      final workoutRecordId = recordResult.value.id;

      final set1Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 1,
          startedAt: startedAt,
        ),
      );

      final pos1 = await workoutRecordRepository.upsertWorkoutSetExerciseRecord(
        WorkoutSetExerciseRecordInput(
          workoutSetExerciseId: setExerciseDto.id,
          workoutRecordId: workoutRecordId,
          workoutSetRecordId: set1Result.value.id,
          exerciseId: fixture.primaryId,
          position: 1,
          reps: 8,
          weight: 60000,
          difficulty: difficulty,
        ),
      );
      expect(pos1.isOk(), isTrue);

      final conflictingPos2 = await workoutRecordRepository
          .upsertWorkoutSetExerciseRecord(
            WorkoutSetExerciseRecordInput(
              workoutSetExerciseId: setExerciseDto.id,
              workoutRecordId: workoutRecordId,
              workoutSetRecordId: set1Result.value.id,
              exerciseId: fixture.optionId,
              position: 2,
              reps: 8,
              weight: 60000,
              difficulty: difficulty,
            ),
          );
      expect(conflictingPos2.isErr(), isTrue);
      expect(conflictingPos2.error.type, OperationErrorTypes.invalidInput);
    });

    test('upsertWorkoutSetExerciseRecord serializes overlapping upserts for different sets of the same slot', () async {
      final db = await testDatabase.db;
      final fixture = await createWorkoutWithOptions(db);
      final setDto = fixture.workout.sets!.first;
      final setExerciseDto = setDto.exercises!.first;
      final startedAt = DateTime(2026, 5, 2, 12, 0);

      final recordResult = await workoutRecordRepository
          .getOrCreateWorkoutRecord(
            WorkoutRecordInput(
              workoutId: fixture.workout.id,
              startedAt: startedAt,
            ),
          );
      final workoutRecordId = recordResult.value.id;

      final set1Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 1,
          startedAt: startedAt,
        ),
      );
      final set2Result = await workoutRecordRepository.upsertWorkoutSetRecord(
        WorkoutSetRecordInput(
          workoutSetId: setDto.id,
          workoutRecordId: workoutRecordId,
          setNumber: 2,
          startedAt: startedAt.add(const Duration(minutes: 2)),
        ),
      );

      final results = await Future.wait([
        workoutRecordRepository.upsertWorkoutSetExerciseRecord(
          WorkoutSetExerciseRecordInput(
            workoutSetExerciseId: setExerciseDto.id,
            workoutRecordId: workoutRecordId,
            workoutSetRecordId: set1Result.value.id,
            exerciseId: fixture.primaryId,
            position: 1,
            reps: 8,
            weight: 60000,
            difficulty: difficulty,
          ),
        ),
        workoutRecordRepository.upsertWorkoutSetExerciseRecord(
          WorkoutSetExerciseRecordInput(
            workoutSetExerciseId: setExerciseDto.id,
            workoutRecordId: workoutRecordId,
            workoutSetRecordId: set2Result.value.id,
            exerciseId: fixture.optionId,
            position: 1,
            reps: 8,
            weight: 60000,
            difficulty: difficulty,
          ),
        ),
      ]);

      final okCount = results.where((r) => r.isOk()).length;
      final errResults = results.where((r) => r.isErr()).toList();
      expect(okCount, 1);
      expect(errResults, hasLength(1));
      expect(errResults.single.error.type, OperationErrorTypes.invalidInput);

      final hydrated = await workoutRecordRepository.getWorkoutRecord(
        workoutRecordId,
      );
      final loggedExerciseIds = hydrated.value.setRecords!
          .expand((s) => s.setExerciseRecords ?? const [])
          .map((e) => e.exerciseId)
          .toSet();
      expect(loggedExerciseIds, hasLength(1));
    });

    test('batchCreateWorkoutRecord and batchUpdateWorkoutRecord validate configured options and consistent group exerciseId', () async {
      final db = await testDatabase.db;
      final fixture = await createWorkoutWithOptions(db);
      final setDto = fixture.workout.sets!.first;
      final setExerciseDto = setDto.exercises!.first;
      final startedAt = DateTime(2026, 5, 3, 8, 0);
      final completedAt = startedAt.add(const Duration(minutes: 40));

      // Reject unconfigured exerciseId in batch create
      final unconfigured = await workoutRecordRepository
          .batchCreateWorkoutRecord(
            WorkoutRecordBatchInput(
              workoutId: fixture.workout.id,
              version: fixture.workout.version,
              startedAt: startedAt,
              completedAt: completedAt,
              sets: [
                WorkoutSetRecordBatchInput(
                  workoutSetId: setDto.id,
                  setNumber: 1,
                  startedAt: startedAt,
                  completedAt: completedAt,
                  exercises: [
                    WorkoutSetExerciseRecordBatchInput(
                      workoutSetExerciseId: setExerciseDto.id,
                      exerciseId: fixture.unrelatedId,
                      position: 1,
                      reps: 8,
                      weight: 50000,
                      difficulty: difficulty,
                    ),
                  ],
                ),
              ],
            ),
          );
      expect(unconfigured.isErr(), isTrue);
      expect(unconfigured.error.type, OperationErrorTypes.invalidInput);

      // Reject inconsistent exerciseId across Set 1 and Set 2 in same group
      final inconsistent = await workoutRecordRepository
          .batchCreateWorkoutRecord(
            WorkoutRecordBatchInput(
              workoutId: fixture.workout.id,
              version: fixture.workout.version,
              startedAt: startedAt,
              completedAt: completedAt,
              sets: [
                WorkoutSetRecordBatchInput(
                  workoutSetId: setDto.id,
                  setNumber: 1,
                  startedAt: startedAt,
                  completedAt: completedAt,
                  exercises: [
                    WorkoutSetExerciseRecordBatchInput(
                      workoutSetExerciseId: setExerciseDto.id,
                      exerciseId: fixture.primaryId,
                      position: 1,
                      reps: 8,
                      weight: 50000,
                      difficulty: difficulty,
                    ),
                  ],
                ),
                WorkoutSetRecordBatchInput(
                  workoutSetId: setDto.id,
                  setNumber: 2,
                  startedAt: startedAt,
                  completedAt: completedAt,
                  exercises: [
                    WorkoutSetExerciseRecordBatchInput(
                      workoutSetExerciseId: setExerciseDto.id,
                      exerciseId: fixture.optionId,
                      position: 1,
                      reps: 8,
                      weight: 50000,
                      difficulty: difficulty,
                    ),
                  ],
                ),
              ],
            ),
          );
      expect(inconsistent.isErr(), isTrue);
      expect(inconsistent.error.type, OperationErrorTypes.invalidInput);

      // Accept consistent configured option across Set 1 and Set 2
      final created = await workoutRecordRepository.batchCreateWorkoutRecord(
        WorkoutRecordBatchInput(
          workoutId: fixture.workout.id,
          version: fixture.workout.version,
          startedAt: startedAt,
          completedAt: completedAt,
          sets: [
            WorkoutSetRecordBatchInput(
              workoutSetId: setDto.id,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: completedAt,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExerciseDto.id,
                  exerciseId: fixture.optionId,
                  position: 1,
                  reps: 10,
                  weight: 45000,
                  difficulty: difficulty,
                ),
              ],
            ),
            WorkoutSetRecordBatchInput(
              workoutSetId: setDto.id,
              setNumber: 2,
              startedAt: startedAt,
              completedAt: completedAt,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExerciseDto.id,
                  exerciseId: fixture.optionId,
                  position: 1,
                  reps: 9,
                  weight: 45000,
                  difficulty: difficulty,
                ),
              ],
            ),
          ],
        ),
      );
      expect(created.isOk(), isTrue);
      expect(await readPersistedMuscleGroups(db, created.value.id), {
        MuscleGroup.pull,
      });
      expect(created.value.muscles.primary, {Muscle.frontDelts});
      expect(created.value.muscles.secondary, {Muscle.chest});

      // batchUpdateWorkoutRecord also rejects inconsistent sets and recomputes muscles when switching back to primary
      final badUpdate = await workoutRecordRepository.batchUpdateWorkoutRecord(
        created.value.id,
        WorkoutRecordBatchInput(
          workoutId: fixture.workout.id,
          version: fixture.workout.version,
          startedAt: startedAt,
          completedAt: completedAt,
          sets: [
            WorkoutSetRecordBatchInput(
              workoutSetId: setDto.id,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: completedAt,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExerciseDto.id,
                  exerciseId: fixture.primaryId,
                  position: 1,
                  reps: 10,
                  weight: 60000,
                  difficulty: difficulty,
                ),
              ],
            ),
            WorkoutSetRecordBatchInput(
              workoutSetId: setDto.id,
              setNumber: 2,
              startedAt: startedAt,
              completedAt: completedAt,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExerciseDto.id,
                  exerciseId: fixture.optionId,
                  position: 1,
                  reps: 9,
                  weight: 45000,
                  difficulty: difficulty,
                ),
              ],
            ),
          ],
        ),
      );
      expect(badUpdate.isErr(), isTrue);
      expect(badUpdate.error.type, OperationErrorTypes.invalidInput);

      final goodUpdate = await workoutRecordRepository.batchUpdateWorkoutRecord(
        created.value.id,
        WorkoutRecordBatchInput(
          workoutId: fixture.workout.id,
          version: fixture.workout.version,
          startedAt: startedAt,
          completedAt: completedAt,
          sets: [
            WorkoutSetRecordBatchInput(
              workoutSetId: setDto.id,
              setNumber: 1,
              startedAt: startedAt,
              completedAt: completedAt,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExerciseDto.id,
                  exerciseId: fixture.primaryId,
                  position: 1,
                  reps: 10,
                  weight: 60000,
                  difficulty: difficulty,
                ),
              ],
            ),
          ],
        ),
      );
      expect(goodUpdate.isOk(), isTrue);
      expect(await readPersistedMuscleGroups(db, goodUpdate.value.id), {
        MuscleGroup.push,
      });
      expect(goodUpdate.value.muscles.primary, {Muscle.chest});
    });
  });
}
