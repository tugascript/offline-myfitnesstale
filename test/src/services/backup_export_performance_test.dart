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

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_snapshot_store.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';

import '../../support/test_database.dart';

int _medianMicros(List<int> samples) {
  final sorted = List<int>.of(samples)..sort();
  return sorted[sorted.length ~/ 2];
}

void main() {
  final testDatabase = TestDatabase();
  const baseUnix = 1700000000;
  const muscles = TargetMuscles(
    primary: {Muscle.chest, Muscle.triceps},
    secondary: {Muscle.shoulders},
  );

  setUpAll(() async {
    await testDatabase.initialize();
    final db = await testDatabase.db;
    final profileId = await db.insert(
      Profile.table,
      Profile.create(
        name: 'Perf User',
        height: 180,
        gender: Gender.male,
        birthdate: DateTime.utc(1995, 5, 10),
      ).toMap(),
    );
    await db.insert(
      System.table,
      System.create(
        theme: ThemeType.system,
        units: Units.metric,
        profileId: profileId,
        notificationsOn: false,
      ).copyWith(initialSetup: SetUpStatus.completed).toMap(),
    );
    await db.insert(
      RemindersConfig.table,
      RemindersConfig.create(
        profileId: profileId,
        workoutsOn: false,
        workoutsReminderTime: TimeOfDayValue.defaultReminder,
        weightRecordsOn: false,
        weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
        macroTrackingOn: false,
        macroTrackingReminderTime: TimeOfDayValue.defaultReminder,
      ).toMap(),
    );
    final batch = db.batch();

    // Seed 500 JSON-heavy workouts
    for (int i = 1; i <= 500; i++) {
      batch.insert(
        Workout.table,
        Workout.create(
          name: 'Perf Workout $i',
          muscleGroups: const {MuscleGroup.push, MuscleGroup.core},
          muscles: muscles,
          difficulty: Difficulty.intermediate,
          totalSets: 4,
          totalReps: 40,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
    }

    // Seed 200 exercises + strength subtype details
    for (int i = 1; i <= 200; i++) {
      batch.insert(
        Exercise.table,
        Exercise.create(
          name: 'Perf Exercise $i',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      batch.insert(
        StrengthExercise.table,
        StrengthExercise.create(
          exerciseId: i,
          muscleGroup: MuscleGroup.push,
          muscles: muscles,
          weightProgress: ExerciseWeightProgress.positive,
        ).toMap(),
      );
    }

    // Seed 3,500 workout_records (JSON-heavy: muscleGroups + muscles per row)
    for (int i = 1; i <= 3500; i++) {
      batch.insert(
        WorkoutRecord.table,
        WorkoutRecord.create(
          workoutId: ((i - 1) % 500) + 1,
          version: 1,
          startedAt: baseUnix + i * 60,
          completedAt: baseUnix + i * 60 + 1800,
          totalSets: 4,
          totalReps: 40,
          totalRestSecs: 300,
          totalVolume: 2000000,
          muscleGroups: const {MuscleGroup.push, MuscleGroup.core},
          muscles: muscles,
          status: ProgressStatus.completed,
        ).toMap(),
      );
    }

    // Seed 3,000 exercise_records
    for (int i = 1; i <= 3000; i++) {
      batch.insert(
        ExerciseRecord.table,
        ExerciseRecord.create(
          exerciseId: ((i - 1) % 200) + 1,
          weight: 80000,
          reps: 10,
          recordDate: baseUnix + i * 60,
        ).toMap(),
      );
    }

    // Seed 200 foods, 300 nutrition logs, 600 meal logs, 2,000 meal log items
    for (int i = 1; i <= 200; i++) {
      batch.insert(
        Food.table,
        Food.create(
          name: 'Perf Food $i',
          category: FoodCategory.meatAndPoultry,
          servingSizeBaseGrams: 100,
          caloriesBase: 250,
          proteinBase: 20,
          carbsBase: 25,
          fatBase: 8,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
    }
    for (int i = 1; i <= 300; i++) {
      final date = DateTime.utc(2025, 1, 1).add(Duration(days: i - 1));
      final numericDate = date.year * 10000 + date.month * 100 + date.day;
      batch.insert(
        DailyNutritionLog.table,
        DailyNutritionLog.create(date: numericDate).toMap(),
      );
    }
    for (int i = 1; i <= 600; i++) {
      batch.insert(
        MealLog.table,
        MealLog.create(
          dailyLogId: ((i - 1) % 300) + 1,
          mealType: MealType.lunch,
          logTime: baseUnix + i * 60,
          totalCalories: 500,
          totalProtein: 40,
          totalCarbs: 50,
          totalFat: 16,
        ).toMap(),
      );
    }
    for (int i = 1; i <= 2000; i++) {
      batch.insert(
        MealLogItem.table,
        MealLogItem.create(
          mealLogId: ((i - 1) % 600) + 1,
          foodId: ((i - 1) % 200) + 1,
          amount: 100,
          loggedFoodName: 'Perf Food ${((i - 1) % 200) + 1}',
          loggedCalories: 250,
          loggedProtein: 20,
          loggedCarbs: 25,
          loggedFat: 8,
        ).toMap(),
      );
    }

    await batch.commit(noResult: true);
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test('benchmark BackupSnapshotStore capture and isolate encode (~10k rows)', () async {
    final db = await testDatabase.db;
    final store = BackupSnapshotStore();
    final migrationRow = (await db.query(
      Migration.table,
      orderBy:
          '${MigrationColumns.version.orderDesc}, ${MigrationColumns.id.orderDesc}',
      limit: 1,
    )).single;
    final latestMigration = Migration.fromMap(migrationRow);

    final captureSamples = <int>[];
    final encodeSamples = <int>[];
    final totalSamples = <int>[];
    BackupEncodedExport? lastEncoded;

    // 1 warm-up + 5 measured runs
    for (int run = 0; run < 6; run++) {
      final totalWatch = Stopwatch()..start();
      final captureWatch = Stopwatch()..start();
      final snapshotResult = await db.transaction(
        (txn) => store.captureSnapshot(txn, latestMigration),
      );
      captureWatch.stop();
      expect(snapshotResult.isOk(), isTrue);

      final encodeWatch = Stopwatch()..start();
      final encoded = await BackupJsonCodec.encodeExportInIsolate(
        snapshotResult.value,
      );
      encodeWatch.stop();
      totalWatch.stop();

      lastEncoded = encoded;
      if (run > 0) {
        captureSamples.add(captureWatch.elapsedMicroseconds);
        encodeSamples.add(encodeWatch.elapsedMicroseconds);
        totalSamples.add(totalWatch.elapsedMicroseconds);
      }
    }

    final encoded = lastEncoded!;
    expect(encoded.totalRows, greaterThanOrEqualTo(10000));
    expect(encoded.tableCounts[Workout.table], 500);
    expect(encoded.tableCounts[WorkoutRecord.table], 3500);
    expect(encoded.tableCounts[ExerciseRecord.table], 3000);
    expect(encoded.tableCounts[MealLogItem.table], 2000);

    // ignore: avoid_print
    print(
      'BACKUP_EXPORT_BENCHMARK '
      'rows=${encoded.totalRows} '
      'json_bytes=${encoded.jsonContent.length} '
      'capture_us=${_medianMicros(captureSamples)} '
      'encode_us=${_medianMicros(encodeSamples)} '
      'total_us=${_medianMicros(totalSamples)} '
      'capture_samples=$captureSamples '
      'encode_samples=$encodeSamples '
      'total_samples=$totalSamples',
    );

    final rawRoot = jsonDecode(encoded.jsonContent) as Map<String, dynamic>;
    final tablesData = rawRoot['tables_data'] as Map<String, dynamic>;
    expect(
      tablesData.keys.toList(),
      BackupJsonCodec.exportTableQueries.map((q) => q.tableName).toList(),
    );
    expect(
      tablesData.keys.toList().indexOf('weight_records'),
      lessThan(tablesData.keys.toList().indexOf('weight_goals')),
    );

    final workoutRows = tablesData[Workout.table] as List<dynamic>;
    final firstWorkoutDb = (await db.query(
      Workout.table,
      orderBy: WorkoutColumns.id.orderAsc,
      limit: 1,
    )).single;
    expect(workoutRows.first, Workout.fromMap(firstWorkoutDb).toJson());

    final workoutRecordRows = tablesData[WorkoutRecord.table] as List<dynamic>;
    final firstRecordDb = (await db.query(
      WorkoutRecord.table,
      orderBy: WorkoutRecordColumns.id.orderAsc,
      limit: 1,
    )).single;
    expect(
      workoutRecordRows.first,
      WorkoutRecord.fromMap(firstRecordDb).toJson(),
    );

    final decoded = BackupJsonCodec.decodeImportJson(
      encoded.jsonContent,
      latestMigration.version,
    );
    expect(decoded.totalRows, encoded.totalRows);
    expect(decoded.tableCounts, encoded.tableCounts);
  });
}
