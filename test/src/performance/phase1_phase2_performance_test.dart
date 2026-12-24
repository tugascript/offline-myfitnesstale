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

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_db_snapshot_reader.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/weight_records_chart.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/test_database.dart';

Future<({List<int> strengthExIds, List<int> cardioExIds})> _seedDataset(
  Database db,
) async {
  final now = DateTime(2026, 12, 20, 12, 0);
  final nowUnix = DateUtilities.getDateUnix(now);

  final profileId = await db.insert(
    Profile.table,
    Profile.create(
      name: 'Bench User',
      birthdate: DateTime.utc(1992, 3, 10),
      height: 180,
      gender: Gender.male,
    ).toMap(),
  );
  await db.insert(
    System.table,
    System.create(
      profileId: profileId,
      units: Units.metric,
      theme: ThemeType.light,
      notificationsOn: false,
    ).copyWith(initialSetup: SetUpStatus.completed).toMap(),
  );

  // 20 strength + 10 cardio exercises.
  final strengthExIds = <int>[];
  final cardioExIds = <int>[];
  final muscleGroups = MuscleGroup.values;
  final muscles = Muscle.values;

  for (var i = 0; i < 20; i++) {
    final exId = await db.insert(
      Exercise.table,
      Exercise(
        name: 'Strength Bench $i',
        type: ExerciseType.strength,
        createdBy: CreatedBy.user,
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
    await db.insert(
      StrengthExercise.table,
      StrengthExercise(
        exerciseId: exId,
        muscleGroup: muscleGroups[i % muscleGroups.length],
        muscles: TargetMuscles(
          primary: {muscles[i % muscles.length]},
          secondary: {muscles[(i + 1) % muscles.length]},
        ),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
    strengthExIds.add(exId);
  }

  for (var i = 0; i < 10; i++) {
    final exId = await db.insert(
      Exercise.table,
      Exercise(
        name: 'Cardio Bench $i',
        type: ExerciseType.cardio,
        createdBy: CreatedBy.user,
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
    await db.insert(
      CardioExercise.table,
      CardioExercise(
        exerciseId: exId,
        defaultMode: CardioBaseMode.units,
        unitType: CardioUnitType.distance,
        unit: 'm',
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
    cardioExIds.add(exId);
  }

  // 2 workout templates (1 strength, 1 cardio) + set & exercise templates for FKs.
  final strengthWorkoutId = await db.insert(
    Workout.table,
    Workout(
      name: 'Bench Strength Workout',
      difficulty: Difficulty.intermediate,
      version: 1,
      totalSets: 27,
      totalReps: 216,
      editorType: EditorType.basic,
      isFavorite: false,
      muscleGroups: const {MuscleGroup.push, MuscleGroup.legs},
      muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthSetId = await db.insert(
    WorkoutSet.table,
    WorkoutSet(
      position: 0,
      workoutId: strengthWorkoutId,
      workoutVersion: 1,
      setType: WorkoutSetType.standard,
      minSets: 3,
      recommendedRestSecs: 90,
      totalExercises: 1,
      totalReps: 24,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthWseId = await db.insert(
    WorkoutSetExercise.table,
    WorkoutSetExercise(
      workoutId: strengthWorkoutId,
      workoutVersion: 1,
      workoutSetId: strengthSetId,
      exerciseId: strengthExIds.first,
      position: 0,
      minReps: 8,
      toMaxReps: false,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );

  final cardioWorkoutId = await db.insert(
    Workout.table,
    Workout(
      name: 'Bench Cardio Workout',
      difficulty: Difficulty.intermediate,
      version: 1,
      totalSets: 1,
      totalReps: 1,
      editorType: EditorType.cardio,
      isFavorite: false,
      muscleGroups: const {},
      muscles: const TargetMuscles(primary: {}, secondary: {}),
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioSetId = await db.insert(
    WorkoutCardioSet.table,
    WorkoutCardioSet(
      position: 0,
      workoutId: cardioWorkoutId,
      workoutVersion: 1,
      setType: CardioSetType.constant,
      restSecs: 30,
      rounds: 1,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioWcseId = await db.insert(
    WorkoutCardioSetExercise.table,
    WorkoutCardioSetExercise(
      position: 0,
      workoutId: cardioWorkoutId,
      workoutVersion: 1,
      workoutCardioSetId: cardioSetId,
      exerciseId: cardioExIds.first,
      mode: CardioBaseMode.units,
      quantity: 1000,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );

  // 365 weight records.
  final weightBatch = db.batch();
  for (var i = 0; i < 365; i++) {
    final d = now.subtract(Duration(days: 364 - i));
    final u = DateUtilities.getDateUnix(d);
    weightBatch.insert(
      WeightRecord.table,
      WeightRecord(
        weight: 80000 - (i * 10) + ((i % 5) * 150),
        recordDate: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
  }
  await weightBatch.commit(noResult: true);

  // 60 completed workouts over 12 weeks (45 strength with 1,200 sets, 15 cardio with 300 sets).
  for (var i = 0; i < 45; i++) {
    final d = now.subtract(Duration(days: (i * 75) ~/ 45));
    final u = DateUtilities.getDateUnix(d);
    final wrId = await db.insert(
      WorkoutRecord.table,
      WorkoutRecord(
        workoutId: strengthWorkoutId,
        version: 1,
        totalSets: 27,
        totalReps: 216,
        totalRestSecs: 0,
        totalVolume: 0,
        muscleGroups: const {MuscleGroup.push},
        muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: u - 3600,
        status: ProgressStatus.completed,
        completedAt: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
    final srId = await db.insert(
      WorkoutSetRecord.table,
      WorkoutSetRecord(
        workoutSetId: strengthSetId,
        workoutRecordId: wrId,
        setNumber: 1,
        startedAt: u - 3600,
        completedAt: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
    final setBatch = db.batch();
    final setsPerWorkout = i < 30 ? 27 : 26; // 30*27 + 15*26 = 1200 sets
    for (var s = 0; s < setsPerWorkout; s++) {
      setBatch.insert(
        WorkoutSetExerciseRecord.table,
        WorkoutSetExerciseRecord(
          workoutSetExerciseId: strengthWseId,
          workoutRecordId: wrId,
          workoutSetRecordId: srId,
          exerciseId: strengthExIds[(i + s) % strengthExIds.length],
          position: s,
          reps: 8,
          weightGrams: 60000 + (s * 2500),
          difficulty: const WorkoutSetExerciseDifficulty(
            value: 2,
            type: WorkoutSetExerciseDifficultyType.rir,
          ),
          createdAt: u,
          updatedAt: u,
        ).toMap(),
      );
    }
    await setBatch.commit(noResult: true);
  }

  for (var i = 0; i < 15; i++) {
    final d = now.subtract(Duration(days: (i * 75) ~/ 15));
    final u = DateUtilities.getDateUnix(d);
    final wrId = await db.insert(
      WorkoutRecord.table,
      WorkoutRecord(
        workoutId: cardioWorkoutId,
        version: 1,
        totalSets: 1,
        totalReps: 1,
        totalRestSecs: 0,
        totalVolume: 0,
        muscleGroups: const {},
        muscles: const TargetMuscles(primary: {}, secondary: {}),
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: u - 1800,
        status: ProgressStatus.completed,
        completedAt: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
    final csrId = await db.insert(
      WorkoutCardioSetRecord.table,
      WorkoutCardioSetRecord(
        workoutCardioSetId: cardioSetId,
        workoutRecordId: wrId,
        roundNumber: 1,
        startedAt: u - 1800,
        completedAt: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
    final cBatch = db.batch();
    for (var s = 0; s < 20; s++) {
      cBatch.insert(
        WorkoutCardioSetExerciseRecord.table,
        WorkoutCardioSetExerciseRecord(
          workoutCardioSetExerciseId: cardioWcseId,
          workoutRecordId: wrId,
          workoutCardioSetRecordId: csrId,
          exerciseId: cardioExIds[(i + s) % cardioExIds.length],
          position: s,
          mode: CardioBaseMode.units,
          quantity: 1000,
          durationSecs: 240,
          rpe: 7,
          createdAt: u,
          updatedAt: u,
        ).toMap(),
      );
    }
    await cBatch.commit(noResult: true);
  }

  // 1,500 cardio exercise records (exact 200 on cardioExIds.first).
  final cardioRecBatch = db.batch();
  for (var i = 0; i < 1500; i++) {
    final exId = i < 200
        ? cardioExIds.first
        : cardioExIds[1 + (i % (cardioExIds.length - 1))];
    final d = now.subtract(Duration(days: i % 360));
    final u = DateUtilities.getDateUnix(d);
    cardioRecBatch.insert(
      CardioExerciseRecord.table,
      CardioExerciseRecord(
        exerciseId: exId,
        mode: CardioBaseMode.units,
        quantity: 5000 + (i % 10) * 250,
        durationSecs: 1500 + (i % 10) * 30,
        rpe: (i % 10) + 1,
        recordDate: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
  }
  await cardioRecBatch.commit(noResult: true);

  // 1,500 food rows to reach ~5,000+ total rows.
  final foodBatch = db.batch();
  for (var i = 0; i < 1500; i++) {
    foodBatch.insert(
      Food.table,
      Food(
        name: 'Bench Food $i',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 200 + (i % 300),
        proteinBase: 20,
        carbsBase: 25,
        fatBase: 5,
        createdBy: CreatedBy.user,
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
  }
  await foodBatch.commit(noResult: true);

  return (strengthExIds: strengthExIds, cardioExIds: cardioExIds);
}

void main() {
  late TestDatabase testDb;
  late Directory tempDir;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    testDb = TestDatabase();
    await testDb.initialize();
    tempDir = await Directory.systemTemp.createTemp('mft_perf_bench_');
  });

  tearDown(() async {
    await testDb.destroy();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('DB_SNAPSHOT_READ_5000', () async {
    final db = await DatabaseHelper().db;
    await _seedDataset(db);
    final snapshotPath = p.join(tempDir.path, 'bench_snapshot.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);
    final fileBytes = await File(snapshotPath).length();

    final swCold = Stopwatch()..start();
    final coldDecoded = await BackupDbSnapshotReader.readAndValidate(
      filePath: snapshotPath,
      expectedMigrationVersion: 1,
    );
    swCold.stop();

    final swWarm = Stopwatch()..start();
    final decoded = await BackupDbSnapshotReader.readAndValidate(
      filePath: snapshotPath,
      expectedMigrationVersion: 1,
    );
    swWarm.stop();

    expect(decoded.totalRows, greaterThan(4500));
    expect(coldDecoded.totalRows, decoded.totalRows);
    // ignore: avoid_print
    print(
      'BENCH DB_SNAPSHOT_READ_5000: cold_us=${swCold.elapsedMicroseconds} '
      'warm_us=${swWarm.elapsedMicroseconds} '
      'total_rows=${decoded.totalRows} file_bytes=$fileBytes',
    );
  });

  test('TRAINING_ANALYTICS_12W', () async {
    final db = await DatabaseHelper().db;
    await _seedDataset(db);
    final repo = WorkoutRecordRepository.create();
    final now = DateTime(2026, 12, 20, 12, 0);

    // Seed historical completed workouts outside the 12W window for selectivity.
    final sampleWr = (await db.query(WorkoutRecord.table, limit: 1)).single;
    final oldUnix = DateTime(2025, 1, 1).millisecondsSinceEpoch ~/ 1000;
    final oldBatch = db.batch();
    for (var i = 0; i < 60; i++) {
      final copy = Map<String, Object?>.from(sampleWr)
        ..remove('id')
        ..['started_at'] = oldUnix + i * 3600
        ..['completed_at'] = oldUnix + i * 3600 + 1800
        ..['created_at'] = oldUnix + i * 3600
        ..['updated_at'] = oldUnix + i * 3600;
      oldBatch.insert(WorkoutRecord.table, copy);
    }
    await oldBatch.commit(noResult: true);

    final plan = await db.rawQuery(
      "EXPLAIN QUERY PLAN SELECT wr.id, wr.completed_at, w.editor_type "
      "FROM workout_records wr "
      "LEFT JOIN workouts w ON w.id = wr.workout_id AND w.version = wr.version "
      "WHERE wr.status = 'completed' AND wr.completed_at >= 1700000000 AND wr.completed_at < 1800000000",
    );
    // ignore: avoid_print
    print('EQP TRAINING_ANALYTICS_12W: $plan');
    expect(
      plan.any(
        (row) => row.values.any(
          (v) =>
              v.toString().contains('idx_workout_records_status_completed_at'),
        ),
      ),
      isTrue,
    );

    final swCold = Stopwatch()..start();
    final coldResult = await repo.getTrainingAnalytics(weeks: 12, now: now);
    swCold.stop();
    expect(coldResult.isOk(), isTrue);

    final sw = Stopwatch()..start();
    final result = await repo.getTrainingAnalytics(weeks: 12, now: now);
    sw.stop();

    expect(result.isOk(), isTrue);
    expect(result.value.totalSessions, 60);
    // ignore: avoid_print
    print(
      'BENCH TRAINING_ANALYTICS_12W: cold_us=${swCold.elapsedMicroseconds} '
      'warm_us=${sw.elapsedMicroseconds} '
      'sessions=${result.value.totalSessions} sets=${result.value.totalStrengthSets}',
    );
  });

  test('CARDIO_HISTORY_LOAD_200', () async {
    final db = await DatabaseHelper().db;
    final seeded = await _seedDataset(db);
    final exId = seeded.cardioExIds.first;
    final repo = ExerciseRecordRepository.create();
    final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
    addTearDown(cubit.close);

    final swLoad = Stopwatch()..start();
    await cubit.getCardioExerciseRecords(
      exerciseId: exId,
      pagination: const PageRequest(limit: 1000),
    );
    swLoad.stop();
    expect(cubit.state.cardioRecords.length, 200);

    final swCreate = Stopwatch()..start();
    final created = await cubit.createCardioExerciseRecord(
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.units,
        quantity: 6000,
        durationSecs: 1800,
        rpe: const Nullable(7),
        recordDate: DateTime(2026, 12, 20, 12, 0),
      ),
    );
    swCreate.stop();

    expect(created, isNotNull);
    expect(cubit.state.cardioRecords.length, 201);
    // ignore: avoid_print
    print(
      'BENCH CARDIO_HISTORY_LOAD_200: load_us=${swLoad.elapsedMicroseconds} '
      'create_us=${swCreate.elapsedMicroseconds} count=${cubit.state.cardioRecords.length}',
    );
  });

  testWidgets('WEIGHT_CHART_REBUILD_365', (tester) async {
    final now = DateTime(2026, 12, 20, 12, 0);
    final records = List<WeightRecordDto>.generate(365, (i) {
      final d = now.subtract(Duration(days: 364 - i));
      return WeightRecordDto(
        id: i + 1,
        weight: 80000 - (i * 10) + ((i % 5) * 150),
        fatPercentage: null,
        recordDate: d,
      );
    });

    VoidCallback? triggerRebuild;
    VoidCallback? toggleUnits;
    var counter = 0;
    var units = Units.metric;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          extensions: [AppColorsExtension.light],
        ),
        home: AppSizesScope(
          sizes: AppSizes.forScreenSize(AppScreenSize.md),
          appBarTokens: AppBarTokens.forScreenSize(AppScreenSize.md),
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                triggerRebuild = () => setState(() => counter++);
                toggleUnits = () => setState(
                  () => units = units == Units.metric
                      ? Units.imperial
                      : Units.metric,
                );
                return Column(
                  children: [
                    Text('$counter'),
                    WeightRecordsChart(units: units, records: records),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final swMemoized = Stopwatch()..start();
    for (var i = 0; i < 50; i++) {
      triggerRebuild!();
      await tester.pump();
    }
    swMemoized.stop();

    final swRecompute = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      toggleUnits!();
      await tester.pump();
    }
    swRecompute.stop();

    expect(find.byType(WeightRecordsChart), findsOneWidget);
    // ignore: avoid_print
    print(
      'BENCH WEIGHT_CHART_REBUILD_365: memoized_50_us=${swMemoized.elapsedMicroseconds} '
      'recompute_10_us=${swRecompute.elapsedMicroseconds}',
    );
  });

  testWidgets('STRENGTH_CHART_REBUILD_365', (tester) async {
    const exercise = ExerciseDto(
      id: 1,
      name: 'Bench Strength',
      description: 'Compound lift',
      difficulty: Difficulty.intermediate,
      createdBy: CreatedBy.user,
      details: StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
    final now = DateTime(2026, 12, 20, 12, 0);
    final records = List<ExerciseRecordDto>.generate(365, (i) {
      final d = now.subtract(Duration(days: 364 - i));
      final weight = 80000 + (i * 50) + ((i % 4) * 1000);
      return ExerciseRecordDto(
        id: i + 1,
        exerciseId: 1,
        weight: weight,
        reps: 5,
        maxStrength: (weight * (1 + 5 / 30)).round(),
        recordDate: d,
        exercise: exercise,
      );
    });

    VoidCallback? triggerRebuild;
    VoidCallback? toggleUnits;
    var counter = 0;
    var units = Units.metric;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          extensions: [AppColorsExtension.light],
        ),
        home: AppSizesScope(
          sizes: AppSizes.forScreenSize(AppScreenSize.md),
          appBarTokens: AppBarTokens.forScreenSize(AppScreenSize.md),
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                triggerRebuild = () => setState(() => counter++);
                toggleUnits = () => setState(
                  () => units = units == Units.metric
                      ? Units.imperial
                      : Units.metric,
                );
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      Text('$counter'),
                      ExerciseRecordsChart(
                        units: units,
                        records: records,
                        exercise: exercise,
                        isLoading: false,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final swMemoized = Stopwatch()..start();
    for (var i = 0; i < 50; i++) {
      triggerRebuild!();
      await tester.pump();
    }
    swMemoized.stop();

    final swRecompute = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      toggleUnits!();
      await tester.pump();
    }
    swRecompute.stop();

    expect(find.byType(ExerciseRecordsChart), findsOneWidget);
    // ignore: avoid_print
    print(
      'BENCH STRENGTH_CHART_REBUILD_365: memoized_50_us=${swMemoized.elapsedMicroseconds} '
      'recompute_10_us=${swRecompute.elapsedMicroseconds}',
    );
  });

  test('DB_SNAPSHOT_READ_LARGE', () async {
    final db = await DatabaseHelper().db;
    await _seedDataset(db);

    // Grow dataset to ~25,000 rows by inserting 20,000 additional foods.
    final nowUnix = DateUtilities.getDateUnix(DateTime(2026, 12, 20, 12, 0));
    final batch = db.batch();
    for (var i = 0; i < 20000; i++) {
      batch.insert(
        Food.table,
        Food(
          name: 'Large Bench Food $i',
          category: FoodCategory.meatAndPoultry,
          servingSizeBaseGrams: 100,
          caloriesBase: 150 + (i % 400),
          proteinBase: 15,
          carbsBase: 20,
          fatBase: 4,
          createdBy: CreatedBy.user,
          createdAt: nowUnix,
          updatedAt: nowUnix,
        ).toMap(),
      );
    }
    await batch.commit(noResult: true);

    final snapshotPath = p.join(tempDir.path, 'large_snapshot.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);
    final fileBytes = await File(snapshotPath).length();

    final rssBefore = ProcessInfo.currentRss;
    final swCold = Stopwatch()..start();
    final coldDecoded = await BackupDbSnapshotReader.readAndValidate(
      filePath: snapshotPath,
      expectedMigrationVersion: 1,
    );
    swCold.stop();
    final rssAfter = ProcessInfo.currentRss;

    final swWarm = Stopwatch()..start();
    final warmDecoded = await BackupDbSnapshotReader.readAndValidate(
      filePath: snapshotPath,
      expectedMigrationVersion: 1,
    );
    swWarm.stop();

    expect(coldDecoded.totalRows, greaterThan(24000));
    expect(warmDecoded.totalRows, coldDecoded.totalRows);

    // Inject 500 orphaned FK violations and time fail-fast rejection.
    final badSnapshotPath = p.join(tempDir.path, 'large_bad_fk.db');
    await File(snapshotPath).copy(badSnapshotPath);
    final badDb = await openDatabase(badSnapshotPath, singleInstance: false);
    try {
      await badDb.execute('PRAGMA foreign_keys = OFF');
      final fkBatch = badDb.batch();
      for (var i = 0; i < 500; i++) {
        fkBatch.insert(
          CardioExerciseRecord.table,
          CardioExerciseRecord(
            exerciseId: 888888 + i,
            mode: CardioBaseMode.units,
            quantity: 1000,
            durationSecs: 600,
            rpe: 5,
            recordDate: nowUnix,
            createdAt: nowUnix,
            updatedAt: nowUnix,
          ).toMap(),
        );
      }
      await fkBatch.commit(noResult: true);
    } finally {
      await badDb.close();
    }

    final swReject = Stopwatch()..start();
    await expectLater(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: badSnapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
    swReject.stop();

    // ignore: avoid_print
    print(
      'BENCH DB_SNAPSHOT_READ_LARGE: cold_us=${swCold.elapsedMicroseconds} '
      'warm_us=${swWarm.elapsedMicroseconds} '
      'reject_fk_us=${swReject.elapsedMicroseconds} '
      'total_rows=${coldDecoded.totalRows} file_bytes=$fileBytes '
      'rss_before_bytes=$rssBefore rss_after_bytes=$rssAfter',
    );
  });
}
