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
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/video_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutRepository = WorkoutRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createStrengthExercise(
    Database db, {
    MuscleGroup muscleGroup = MuscleGroup.push,
    Muscle primary = Muscle.chest,
    Set<Muscle> secondary = const {},
  }) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName('strength-ex'),
        type: ExerciseType.strength,
        difficulty: Difficulty.intermediate,
      ),
      details: StrengthExerciseDetails(
        muscleGroup: muscleGroup,
        muscles: TargetMuscles(primary: {primary}, secondary: secondary),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  Future<int> createCardioExercise(Database db) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: uniqueName('cardio-ex'),
        type: ExerciseType.cardio,
        difficulty: Difficulty.beginner,
      ),
      details: const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      ),
    );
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

  test('duplicates strength workout with sets, exercises, and alternatives at v1 as user', () async {
    final db = await testDatabase.db;
    final ex1 = await createStrengthExercise(db);
    final ex2 = await createStrengthExercise(db, primary: Muscle.triceps);
    final alt1 = await createStrengthExercise(db, primary: Muscle.chest);

    final sourceWorkoutId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Push Day',
        description: 'Heavy chest & triceps',
        difficulty: Difficulty.advanced,
        phase: WorkoutPhase.maxStrength,
        muscleGroups: const {MuscleGroup.push},
        muscles: const TargetMuscles(
          primary: {Muscle.chest, Muscle.triceps},
          secondary: {},
        ),
        isFavorite: true,
        createdBy: CreatedBy.system,
        editorType: EditorType.advanced,
        totalSets: 3,
        totalReps: 24,
        version: 1,
      ).toMap(),
    );

    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceWorkoutId,
        setType: WorkoutSetType.superSet,
        minSets: 3,
        maxSets: 4,
        recommendedRestSecs: 90,
        maxRestSecs: 120,
        totalExercises: 2,
        totalReps: 24,
        workoutVersion: 1,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final setEx1Id = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceWorkoutId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: ex1,
        minReps: 6,
        maxReps: 8,
        toMaxReps: true,
        difficulty: const WorkoutSetExerciseDifficulty(
          type: WorkoutSetExerciseDifficultyType.rpe,
          value: 8,
        ),
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 2,
        workoutId: sourceWorkoutId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: ex2,
        minReps: 10,
        maxReps: 12,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    await db.insert(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOption.create(
        workoutId: sourceWorkoutId,
        workoutSetId: setId,
        workoutSetExerciseId: setEx1Id,
        workoutVersion: 1,
        exerciseId: alt1,
        position: 1,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final result = await workoutRepository.duplicateWorkout(sourceWorkoutId);
    expect(result.isOk(), isTrue);

    final dup = result.value;
    expect(dup.id, isNot(sourceWorkoutId));
    expect(dup.name, '(Duplicated) Push Day');
    expect(dup.description, 'Heavy chest & triceps');
    expect(dup.difficulty, Difficulty.advanced);
    expect(dup.phase, WorkoutPhase.maxStrength);
    expect(dup.editorType, EditorType.advanced);
    expect(dup.createdBy, CreatedBy.user);
    expect(dup.isFavorite, isFalse);
    expect(dup.version, 1);
    expect(dup.sets, hasLength(1));
    expect(dup.sets!.first.id, isNot(setId));
    expect(dup.sets!.first.setType, WorkoutSetType.superSet);
    expect(dup.sets!.first.exercises, hasLength(2));
    expect(dup.sets!.first.exercises![0].id, isNot(setEx1Id));
    expect(dup.sets!.first.exercises![0].exerciseId, ex1);
    expect(dup.sets!.first.exercises![0].toMaxReps, isTrue);
    expect(dup.sets!.first.exercises![0].options, hasLength(1));
    expect(dup.sets!.first.exercises![0].options!.first.exerciseId, alt1);
    expect(dup.sets!.first.exercises![1].exerciseId, ex2);

    final dupRecords = await db.query(
      WorkoutRecord.table,
      where: '${WorkoutRecordColumns.workoutId.value} = ?',
      whereArgs: [dup.id],
    );
    expect(dupRecords, isEmpty);

    final reloaded = await workoutRepository.getWorkout(dup.id);
    expect(reloaded.isOk(), isTrue);
    expect(dup.totalSets, reloaded.value.totalSets);
    expect(dup.totalReps, reloaded.value.totalReps);
    expect(dup.muscleGroups, reloaded.value.muscleGroups);
    expect(dup.muscles, reloaded.value.muscles);
  });

  test(
    'duplicates cardio workout with cardio sets and cardio exercises',
    () async {
      final db = await testDatabase.db;
      final cardioEx = await createCardioExercise(db);

      final sourceId = await db.insert(
        Workout.table,
        Workout.create(
          name: 'HIIT Run',
          difficulty: Difficulty.intermediate,
          editorType: EditorType.cardio,
          totalSets: 4,
          totalReps: 0,
        ).toMap(),
      );

      final cardioSetId = await db.insert(
        WorkoutCardioSet.table,
        WorkoutCardioSet.create(
          position: 1,
          workoutId: sourceId,
          workoutVersion: 1,
          setType: CardioSetType.interval,
          restSecs: 30,
          rounds: 4,
        ).toMap(),
      );

      await db.insert(
        WorkoutCardioSetExercise.table,
        WorkoutCardioSetExercise.create(
          position: 1,
          workoutId: sourceId,
          workoutVersion: 1,
          workoutCardioSetId: cardioSetId,
          exerciseId: cardioEx,
          mode: CardioBaseMode.time,
          quantity: 60,
          restSecs: 15,
        ).toMap(),
      );

      final result = await workoutRepository.duplicateWorkout(
        sourceId,
        name: '  Custom HIIT  ',
      );
      expect(result.isOk(), isTrue);

      final dup = result.value;
      expect(dup.name, 'Custom HIIT');
      expect(dup.isCardio, isTrue);
      expect(dup.cardioSets, hasLength(1));
      expect(dup.cardioSets!.first.id, isNot(cardioSetId));
      expect(dup.cardioSets!.first.rounds, 4);
      expect(dup.cardioSets!.first.exercises, hasLength(1));
      expect(dup.cardioSets!.first.exercises!.first.exerciseId, cardioEx);
      expect(dup.cardioSets!.first.exercises!.first.quantity, 60);
    },
  );

  test('multi-version source workout clones only latest version into v1 without records', () async {
    final db = await testDatabase.db;
    final exV1 = await createStrengthExercise(db);
    final exV2 = await createStrengthExercise(db, primary: Muscle.lats);

    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Versioned Workout',
        difficulty: Difficulty.beginner,
        version: 2,
        totalSets: 3,
        totalReps: 30,
      ).toMap(),
    );

    // Version 1 set (historical)
    final v1SetId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 2,
        recommendedRestSecs: 60,
        workoutVersion: 1,
        totalExercises: 1,
        totalReps: 10,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 1,
        workoutSetId: v1SetId,
        exerciseId: exV1,
        minReps: 5,
      ).toMap(),
    );

    // Version 2 set (current)
    final v2SetId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        workoutVersion: 2,
        totalExercises: 1,
        totalReps: 30,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 2,
        workoutSetId: v2SetId,
        exerciseId: exV2,
        minReps: 10,
      ).toMap(),
    );

    await db.insert(
      WorkoutRecord.table,
      WorkoutRecord.create(
        workoutId: sourceId,
        version: 1,
        startedAt: DateUtilities.getNowUtcUnix(),
      ).toMap(),
    );

    final result = await workoutRepository.duplicateWorkout(sourceId);
    expect(result.isOk(), isTrue);

    final dup = result.value;
    expect(dup.version, 1);
    expect(dup.sets, hasLength(1));
    expect(dup.sets!.first.minSets, 3);
    expect(dup.sets!.first.exercises, hasLength(1));
    expect(dup.sets!.first.exercises!.first.exerciseId, exV2);
  });

  test('auto-numbers default duplicates, treats whitespace as default, rejects custom collisions, and handles notFound', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Empty Workout',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );

    final first = await workoutRepository.duplicateWorkout(sourceId);
    expect(first.isOk(), isTrue);
    expect(first.value.name, '(Duplicated) Empty Workout');
    expect(first.value.sets, isEmpty);

    final second = await workoutRepository.duplicateWorkout(
      sourceId,
      name: '   ',
    );
    expect(second.isOk(), isTrue);
    expect(second.value.name, '(Duplicated 2) Empty Workout');

    final third = await workoutRepository.duplicateWorkout(sourceId);
    expect(third.isOk(), isTrue);
    expect(third.value.name, '(Duplicated 3) Empty Workout');

    final collision = await workoutRepository.duplicateWorkout(
      sourceId,
      name: '(Duplicated) Empty Workout',
    );
    expect(collision.isErr(), isTrue);
    expect(collision.error.type, SingleErrorTypes.invalidInput);

    final missing = await workoutRepository.duplicateWorkout(999999);
    expect(missing.isErr(), isTrue);
    expect(missing.error.type, SingleErrorTypes.notFound);
  });

  test('duplicates basic workout preserving media, muscles, totals, and keeps source intact after duplicate deletion', () async {
    final db = await testDatabase.db;
    final ex = await createStrengthExercise(
      db,
      secondary: const {Muscle.triceps},
    );
    const picture = PictureData(
      storage: PictureStorage.files,
      uri: 'workouts/basic.jpg',
    );
    const video = VideoData(
      platform: VideoPlatform.youtube,
      uri: 'https://youtube.com/watch?v=abc123',
    );

    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Basic Full',
        difficulty: Difficulty.beginner,
        editorType: EditorType.basic,
        picture: picture,
        video: video,
        muscleGroups: const {MuscleGroup.push},
        muscles: const TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
        totalSets: 3,
        totalReps: 30,
      ).toMap(),
    );

    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 60,
        workoutVersion: 1,
        totalExercises: 1,
        totalReps: 30,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: ex,
        minReps: 10,
      ).toMap(),
    );
    await db.insert(
      WorkoutRecord.table,
      WorkoutRecord.create(
        workoutId: sourceId,
        version: 1,
        startedAt: DateUtilities.getNowUtcUnix(),
      ).toMap(),
    );

    final result = await workoutRepository.duplicateWorkout(sourceId);
    expect(result.isOk(), isTrue);

    final dup = result.value;
    expect(dup.editorType, EditorType.basic);
    expect(dup.picture, PictureDto.fromModel(picture));
    expect(dup.video, VideoDto.fromModel(video));
    expect(dup.muscleGroups, const {MuscleGroup.push});
    expect(
      dup.muscles,
      const TargetMuscles(primary: {Muscle.chest}, secondary: {Muscle.triceps}),
    );
    expect(dup.totalSets, 3);
    expect(dup.totalReps, 30);

    final deleteResult = await workoutRepository.deleteWorkout(dup.id);
    expect(deleteResult.isOk(), isTrue);

    final sourceStillExists = await workoutRepository.getWorkout(sourceId);
    expect(sourceStillExists.isOk(), isTrue);
    expect(sourceStillExists.value.sets, hasLength(1));

    final sourceRecords = await db.query(
      WorkoutRecord.table,
      where: '${WorkoutRecordColumns.workoutId.value} = ?',
      whereArgs: [sourceId],
    );
    expect(sourceRecords, hasLength(1));
  });

  test('reuses lowest unused suffix gap and batch-clones multi-set workouts accurately', () async {
    final db = await testDatabase.db;
    final ex1 = await createStrengthExercise(db);
    final ex2 = await createStrengthExercise(db, primary: Muscle.triceps);
    final alt = await createStrengthExercise(db, primary: Muscle.shoulders);

    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Batch Bench',
        difficulty: Difficulty.intermediate,
        editorType: EditorType.advanced,
        totalSets: 30,
        totalReps: 300,
      ).toMap(),
    );

    for (int s = 1; s <= 10; s++) {
      final setId = await db.insert(
        WorkoutSet.table,
        WorkoutSet.create(
          position: s,
          workoutId: sourceId,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          workoutVersion: 1,
          totalExercises: 2,
          totalReps: 30,
        ).toMap(),
      );
      for (int e = 1; e <= 2; e++) {
        final seId = await db.insert(
          WorkoutSetExercise.table,
          WorkoutSetExercise.create(
            position: e,
            workoutId: sourceId,
            workoutVersion: 1,
            workoutSetId: setId,
            exerciseId: e == 1 ? ex1 : ex2,
            minReps: 8,
            maxReps: 10,
          ).toMap(),
        );
        await db.insert(
          WorkoutSetExerciseOption.table,
          WorkoutSetExerciseOption.create(
            workoutId: sourceId,
            workoutSetId: setId,
            workoutSetExerciseId: seId,
            workoutVersion: 1,
            exerciseId: alt,
            position: 1,
          ).toMap(),
        );
      }
    }

    // Seed gap: (Duplicated), (Duplicated 2), (Duplicated 4) exist -> next must pick 3
    final d1 = await workoutRepository.duplicateWorkout(sourceId);
    final d2 = await workoutRepository.duplicateWorkout(sourceId);
    final d4 = await workoutRepository.duplicateWorkout(
      sourceId,
      name: '(Duplicated 4) Batch Bench',
    );
    expect(d1.value.name, '(Duplicated) Batch Bench');
    expect(d2.value.name, '(Duplicated 2) Batch Bench');
    expect(d4.value.name, '(Duplicated 4) Batch Bench');

    final d3 = await workoutRepository.duplicateWorkout(sourceId);
    expect(d3.isOk(), isTrue);
    expect(d3.value.name, '(Duplicated 3) Batch Bench');
    expect(d3.value.sets, hasLength(10));
    for (int i = 0; i < 10; i++) {
      final set = d3.value.sets![i];
      expect(set.position, i + 1);
      expect(set.exercises, hasLength(2));
      expect(set.exercises![0].options, hasLength(1));
      expect(set.exercises![0].options!.first.exerciseId, alt);
    }

    // Deleting (Duplicated 2) allows next default duplicate to reuse slot 2
    await workoutRepository.deleteWorkout(d2.value.id);
    final reused = await workoutRepository.duplicateWorkout(sourceId);
    expect(reused.value.name, '(Duplicated 2) Batch Bench');
  });

  test('rolls back transaction cleanly when leaf batch insert fails', () async {
    final db = await testDatabase.db;
    final exId = await createStrengthExercise(db);
    final altId = await createStrengthExercise(db, primary: Muscle.triceps);

    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Rollback Bench',
        difficulty: Difficulty.intermediate,
        editorType: EditorType.advanced,
      ).toMap(),
    );
    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        workoutVersion: 1,
      ).toMap(),
    );
    final setExId = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: exId,
        minReps: 8,
        maxReps: 10,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOption.create(
        workoutId: sourceId,
        workoutSetId: setId,
        workoutSetExerciseId: setExId,
        workoutVersion: 1,
        exerciseId: altId,
        position: 1,
      ).toMap(),
    );

    await db.execute('''
      CREATE TRIGGER fail_option_insert
      BEFORE INSERT ON ${WorkoutSetExerciseOption.table}
      WHEN NEW.workout_id != $sourceId
      BEGIN
        SELECT RAISE(ABORT, 'simulated leaf failure');
      END;
    ''');
    addTearDown(() => db.execute('DROP TRIGGER IF EXISTS fail_option_insert'));

    final result = await workoutRepository.duplicateWorkout(sourceId);
    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.operationFailure);

    final workouts = await db.query(Workout.table);
    final sets = await db.query(WorkoutSet.table);
    final setExercises = await db.query(WorkoutSetExercise.table);
    final options = await db.query(WorkoutSetExerciseOption.table);
    expect(workouts, hasLength(1));
    expect(sets, hasLength(1));
    expect(setExercises, hasLength(1));
    expect(options, hasLength(1));
  });

  test('isolates auto-numbered suffixes across unrelated names, non-canonical numbers, and LIKE special chars', () async {
    final db = await testDatabase.db;
    final targetId = await db.insert(
      Workout.table,
      Workout.create(name: 'Target', difficulty: Difficulty.beginner).toMap(),
    );
    // Unrelated entity with (Duplicated 2) must not reserve slot 2 for Target
    await db.insert(
      Workout.table,
      Workout.create(
        name: '(Duplicated 2) Other',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );
    // First default duplicate & non-canonical "(Duplicated 02) Target"
    await db.insert(
      Workout.table,
      Workout.create(
        name: '(Duplicated) Target',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );
    await db.insert(
      Workout.table,
      Workout.create(
        name: '(Duplicated 02) Target',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );

    final nextTarget = await workoutRepository.duplicateWorkout(targetId);
    expect(nextTarget.isOk(), isTrue);
    expect(nextTarget.value.name, '(Duplicated 2) Target');

    // Special SQLite LIKE characters in source name: %, _, (, )
    final specialId = await db.insert(
      Workout.table,
      Workout.create(
        name: '100% Upper_Body (Heavy)',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );
    final sp1 = await workoutRepository.duplicateWorkout(specialId);
    final sp2 = await workoutRepository.duplicateWorkout(specialId);
    expect(sp1.isOk(), isTrue);
    expect(sp2.isOk(), isTrue);
    expect(sp1.value.name, '(Duplicated) 100% Upper_Body (Heavy)');
    expect(sp2.value.name, '(Duplicated 2) 100% Upper_Body (Heavy)');
  });

  test('duplicates empty cardio workout and multi-version cardio workout (latest version only)', () async {
    final db = await testDatabase.db;
    final cardioEx = await createCardioExercise(db);

    final emptyCardioId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Empty Cardio',
        difficulty: Difficulty.beginner,
        editorType: EditorType.cardio,
      ).toMap(),
    );
    final emptyDup = await workoutRepository.duplicateWorkout(emptyCardioId);
    expect(emptyDup.isOk(), isTrue);
    expect(emptyDup.value.isCardio, isTrue);
    expect(emptyDup.value.cardioSets, isEmpty);

    final versionedCardioId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Interval Run',
        difficulty: Difficulty.intermediate,
        editorType: EditorType.cardio,
        version: 2,
      ).toMap(),
    );
    final v1SetId = await db.insert(
      WorkoutCardioSet.table,
      WorkoutCardioSet.create(
        position: 1,
        workoutId: versionedCardioId,
        workoutVersion: 1,
        setType: CardioSetType.constant,
        restSecs: 0,
        rounds: 1,
      ).toMap(),
    );
    await db.insert(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExercise.create(
        position: 1,
        workoutId: versionedCardioId,
        workoutVersion: 1,
        workoutCardioSetId: v1SetId,
        exerciseId: cardioEx,
        restSecs: 0,
        mode: CardioBaseMode.time,
        quantity: 600,
      ).toMap(),
    );

    final v2SetId = await db.insert(
      WorkoutCardioSet.table,
      WorkoutCardioSet.create(
        position: 1,
        workoutId: versionedCardioId,
        workoutVersion: 2,
        setType: CardioSetType.interval,
        restSecs: 30,
        rounds: 4,
      ).toMap(),
    );
    await db.insert(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExercise.create(
        position: 1,
        workoutId: versionedCardioId,
        workoutVersion: 2,
        workoutCardioSetId: v2SetId,
        exerciseId: cardioEx,
        restSecs: 15,
        mode: CardioBaseMode.time,
        quantity: 120,
      ).toMap(),
    );

    final versionedDup = await workoutRepository.duplicateWorkout(
      versionedCardioId,
    );
    expect(versionedDup.isOk(), isTrue);
    expect(versionedDup.value.version, 1);
    expect(versionedDup.value.cardioSets, hasLength(1));
    expect(
      versionedDup.value.cardioSets!.first.setType,
      CardioSetType.interval,
    );
    expect(versionedDup.value.cardioSets!.first.rounds, 4);
    expect(versionedDup.value.cardioSets!.first.exercises!.first.quantity, 120);
  });

  test('derives duplicate summary from cloned sets and current exercise details without altering source row', () async {
    final db = await testDatabase.db;
    final strengthEx = await createStrengthExercise(
      db,
      muscleGroup: MuscleGroup.push,
      primary: Muscle.chest,
    );

    final staleStrengthSourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Stale Strength Source',
        difficulty: Difficulty.intermediate,
        editorType: EditorType.advanced,
        muscleGroups: const {MuscleGroup.push},
        muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        totalSets: 2,
        totalReps: 16,
      ).toMap(),
    );
    final strengthSetId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: staleStrengthSourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        maxSets: 5,
        recommendedRestSecs: 90,
        workoutVersion: 1,
        totalExercises: 1,
        totalReps: 40,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: staleStrengthSourceId,
        workoutVersion: 1,
        workoutSetId: strengthSetId,
        exerciseId: strengthEx,
        minReps: 6,
        maxReps: 8,
      ).toMap(),
    );

    // Edit the underlying exercise after workout creation, leaving source row stale
    await db.update(
      StrengthExercise.table,
      {
        StrengthExerciseColumns.muscleGroup.value: MuscleGroup.pull.value,
        StrengthExerciseColumns.muscles.value: const TargetMuscles(
          primary: {Muscle.lats},
          secondary: {Muscle.biceps},
        ).toJson(),
      },
      where: '${StrengthExerciseColumns.exerciseId.value} = ?',
      whereArgs: [strengthEx],
    );

    final strengthDupResult = await workoutRepository.duplicateWorkout(
      staleStrengthSourceId,
    );
    expect(strengthDupResult.isOk(), isTrue);
    final strengthDup = strengthDupResult.value;
    expect(strengthDup.totalSets, 5);
    expect(strengthDup.totalReps, 40);
    expect(strengthDup.muscleGroups, const {MuscleGroup.pull});
    expect(
      strengthDup.muscles,
      const TargetMuscles(primary: {Muscle.lats}, secondary: {Muscle.biceps}),
    );

    final strengthReloaded = await workoutRepository.getWorkout(strengthDup.id);
    expect(strengthReloaded.isOk(), isTrue);
    expect(strengthDup.totalSets, strengthReloaded.value.totalSets);
    expect(strengthDup.totalReps, strengthReloaded.value.totalReps);
    expect(strengthDup.muscleGroups, strengthReloaded.value.muscleGroups);
    expect(strengthDup.muscles, strengthReloaded.value.muscles);

    final pullList = await workoutRepository.getWorkouts(
      muscleGroup: MuscleGroup.pull,
      type: ExerciseType.strength,
    );
    expect(pullList.isOk(), isTrue);
    final listedStrengthDup = pullList.value.data.singleWhere(
      (w) => w.id == strengthDup.id,
    );
    expect(listedStrengthDup.totalSets, strengthReloaded.value.totalSets);
    expect(listedStrengthDup.totalReps, strengthReloaded.value.totalReps);
    expect(listedStrengthDup.muscleGroups, strengthReloaded.value.muscleGroups);
    expect(listedStrengthDup.muscles, strengthReloaded.value.muscles);

    // Source workout row must remain untouched
    final sourceRows = await db.query(
      Workout.table,
      where: '${WorkoutColumns.id.value} = ?',
      whereArgs: [staleStrengthSourceId],
    );
    final unchangedSource = Workout.fromMap(sourceRows.single);
    expect(unchangedSource.totalSets, 2);
    expect(unchangedSource.totalReps, 16);
    expect(unchangedSource.muscleGroups, const {MuscleGroup.push});
    expect(
      unchangedSource.muscles,
      const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
    );

    // Cardio workout whose stored totals differ from actual rounds
    final cardioEx = await createCardioExercise(db);
    final staleCardioSourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Stale Cardio Source',
        difficulty: Difficulty.beginner,
        editorType: EditorType.cardio,
        muscleGroups: const {MuscleGroup.push},
        totalSets: 99,
        totalReps: 42,
      ).toMap(),
    );
    final cardioSetId = await db.insert(
      WorkoutCardioSet.table,
      WorkoutCardioSet.create(
        position: 1,
        workoutId: staleCardioSourceId,
        workoutVersion: 1,
        setType: CardioSetType.interval,
        restSecs: 20,
        rounds: 5,
      ).toMap(),
    );
    await db.insert(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExercise.create(
        position: 1,
        workoutId: staleCardioSourceId,
        workoutVersion: 1,
        workoutCardioSetId: cardioSetId,
        exerciseId: cardioEx,
        mode: CardioBaseMode.time,
        quantity: 45,
      ).toMap(),
    );

    final cardioDupResult = await workoutRepository.duplicateWorkout(
      staleCardioSourceId,
    );
    expect(cardioDupResult.isOk(), isTrue);
    final cardioDup = cardioDupResult.value;
    expect(cardioDup.totalSets, 5);
    expect(cardioDup.totalReps, 0);
    expect(cardioDup.muscleGroups, isEmpty);
    expect(cardioDup.muscles, const TargetMuscles(primary: {}, secondary: {}));

    final cardioReloaded = await workoutRepository.getWorkout(cardioDup.id);
    expect(cardioReloaded.isOk(), isTrue);
    expect(cardioDup.totalSets, cardioReloaded.value.totalSets);
    expect(cardioDup.totalReps, cardioReloaded.value.totalReps);
    expect(cardioDup.muscleGroups, cardioReloaded.value.muscleGroups);
    expect(cardioDup.muscles, cardioReloaded.value.muscles);

    final cardioList = await workoutRepository.getWorkouts(
      type: ExerciseType.cardio,
    );
    expect(cardioList.isOk(), isTrue);
    final listedCardioDup = cardioList.value.data.singleWhere(
      (w) => w.id == cardioDup.id,
    );
    expect(listedCardioDup.totalSets, 5);
    expect(listedCardioDup.totalReps, 0);
    expect(listedCardioDup.muscleGroups, isEmpty);

    final cardioSourceRows = await db.query(
      Workout.table,
      where: '${WorkoutColumns.id.value} = ?',
      whereArgs: [staleCardioSourceId],
    );
    final unchangedCardioSource = Workout.fromMap(cardioSourceRows.single);
    expect(unchangedCardioSource.totalSets, 99);
    expect(unchangedCardioSource.totalReps, 42);
    expect(unchangedCardioSource.muscleGroups, const {MuscleGroup.push});
  });

  test('duplicates strength workout active and scheduled targets with remapped IDs while excluding superseded revisions', () async {
    final db = await testDatabase.db;
    final primaryEx = await createStrengthExercise(db);
    final optionEx = await createStrengthExercise(db, primary: Muscle.triceps);

    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Targeted Bench',
        difficulty: Difficulty.intermediate,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.system,
      ).toMap(),
    );
    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        maxSets: 3,
        recommendedRestSecs: 90,
        workoutVersion: 1,
        createdBy: CreatedBy.system,
      ).toMap(),
    );
    final setExId = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: primaryEx,
        minReps: 8,
        maxReps: 10,
        createdBy: CreatedBy.system,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOption.create(
        workoutId: sourceId,
        workoutSetId: setId,
        workoutSetExerciseId: setExId,
        workoutVersion: 1,
        exerciseId: optionEx,
        position: 1,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final int now = DateUtilities.getNowUtcUnix();
    final int pastSupersededTs = now - 10000;
    final int activeTs = now - 1000;
    final int futureTs = now + 86400;

    final upsertRes = await workoutRepository.upsertWorkoutTargets(
      workoutId: sourceId,
      targets: [
        // Superseded primary default -> must NOT be cloned.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: primaryEx,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: pastSupersededTs,
        ),
        // Active primary default -> must be cloned.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: primaryEx,
          targetReps: 10,
          targetWeight: 70000,
          effectiveFrom: activeTs,
        ),
        // Active primary Set 2 override -> must be cloned.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: primaryEx,
          setNumber: 2,
          targetReps: 8,
          targetWeight: 75000,
          effectiveFrom: activeTs,
        ),
        // Active option default -> must be cloned.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: optionEx,
          targetReps: 12,
          targetWeight: 50000,
          effectiveFrom: activeTs,
        ),
        // Scheduled future primary default -> must be cloned.
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: primaryEx,
          targetReps: 10,
          targetWeight: 80000,
          effectiveFrom: futureTs,
        ),
      ],
    );
    expect(upsertRes.isOk(), isTrue);

    final dupResult = await workoutRepository.duplicateWorkout(sourceId);
    expect(dupResult.isOk(), isTrue);
    final duplicated = dupResult.value;
    final dupSet = duplicated.sets!.single;
    final dupSetEx = dupSet.exercises!.single;
    expect(dupSet.id, isNot(setId));
    expect(dupSetEx.id, isNot(setExId));

    // Returned DTO contains the active targets with remapped IDs.
    expect(dupSetEx.targets, hasLength(3));
    for (final target in dupSetEx.targets!) {
      expect(target.workoutSetExerciseId, dupSetEx.id);
    }
    expect(
      dupSetEx.targets!
          .singleWhere((t) => t.exerciseId == primaryEx && t.setNumber == null)
          .targetWeight,
      70000,
    );
    expect(
      dupSetEx.targets!
          .singleWhere((t) => t.exerciseId == primaryEx && t.setNumber == 2)
          .targetWeight,
      75000,
    );
    expect(
      dupSetEx.targets!
          .singleWhere((t) => t.exerciseId == optionEx && t.setNumber == null)
          .targetWeight,
      50000,
    );

    // Persisted getWorkout(duplicated.id) matches returned DTO.
    final reloaded = (await workoutRepository.getWorkout(duplicated.id)).value;
    expect(reloaded.sets!.single.exercises!.single.targets, dupSetEx.targets);

    // Scheduled future target is cloned and active at futureTs.
    final futureReloaded = (await workoutRepository.getWorkout(
      duplicated.id,
      targetsAsOf: futureTs,
    )).value;
    expect(
      futureReloaded.sets!.single.exercises!.single.targets!
          .singleWhere((t) => t.exerciseId == primaryEx && t.setNumber == null)
          .targetWeight,
      80000,
    );

    // Superseded historical revision was excluded; only 4 target rows exist on duplicate.
    final dupTargetRows = await db.query(
      WorkoutSetExerciseTarget.table,
      where: '${WorkoutSetExerciseTargetColumns.workoutId.value} = ?',
      whereArgs: [duplicated.id],
    );
    expect(dupTargetRows, hasLength(4));
    for (final row in dupTargetRows) {
      final model = WorkoutSetExerciseTarget.fromMap(row);
      expect(model.createdBy, CreatedBy.user);
      expect(model.workoutVersion, 1);
      expect(model.workoutSetId, dupSet.id);
      expect(model.workoutSetExerciseId, dupSetEx.id);
      expect(model.effectiveFrom, isNot(pastSupersededTs));
    }

    // Source workout still retains all 5 original target rows.
    final sourceTargetRows = await db.query(
      WorkoutSetExerciseTarget.table,
      where: '${WorkoutSetExerciseTargetColumns.workoutId.value} = ?',
      whereArgs: [sourceId],
    );
    expect(sourceTargetRows, hasLength(5));
  });
}
