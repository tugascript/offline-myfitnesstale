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
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';

/// Inserts an [Exercise] row together with its matching subtype row in
/// `strength_exercises` or `cardio_exercises` and returns the created id.
Future<int> insertExerciseWithDetails(
  DatabaseExecutor db, {
  required Exercise exercise,
  required ExerciseDetails details,
}) async {
  final int exerciseId = await db.insert(
    Exercise.table,
    exercise.copyWith(type: details.type).toMap(),
  );
  switch (details) {
    case final StrengthExerciseDetails strengthDetails:
      await db.insert(
        StrengthExercise.table,
        StrengthExercise.fromDetails(
          exerciseId: exerciseId,
          details: strengthDetails,
        ).toMap(),
      );
    case final CardioExerciseDetails cardioDetails:
      await db.insert(
        CardioExercise.table,
        CardioExercise.fromDetails(
          exerciseId: exerciseId,
          details: cardioDetails,
        ).toMap(),
      );
  }
  return exerciseId;
}

/// Inserts an [ExerciseRecord] row together with its matching subtype row in
/// `strength_exercise_records` or `cardio_exercise_records` and returns the
/// created id.
Future<int> insertExerciseRecordWithDetails(
  DatabaseExecutor db, {
  required ExerciseRecord record,
  required ExerciseRecordDetails details,
}) async {
  final int recordId = await db.insert(
    ExerciseRecord.table,
    record.copyWith(type: details.type).toMap(),
  );
  switch (details) {
    case final StrengthExerciseRecordDetails strengthDetails:
      await db.insert(
        StrengthExerciseRecord.table,
        StrengthExerciseRecord.fromDetails(
          exerciseRecordId: recordId,
          details: strengthDetails,
        ).toMap(),
      );
    case final CardioExerciseRecordDetails cardioDetails:
      await db.insert(
        CardioExerciseRecord.table,
        CardioExerciseRecord.fromDetails(
          exerciseRecordId: recordId,
          details: cardioDetails,
        ).toMap(),
      );
  }
  return recordId;
}

class TestDatabase {
  String? _originalDatabasesPath;
  String? _dbPath;
  Directory? _tempDir;

  Future<void> initialize() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    await DatabaseHelper().resetForTesting();

    _originalDatabasesPath = await databaseFactory.getDatabasesPath();
    _tempDir = await Directory.systemTemp.createTemp('myfitnesstale_test_db_');
    await databaseFactory.setDatabasesPath(_tempDir!.path);

    _dbPath = join(_tempDir!.path, 'app.db');
    await DatabaseHelper().initialize();
  }

  Future<Database> get db async => DatabaseHelper().db;

  Future<void> clearWorkoutTables() async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete(WorkoutCardioSetExerciseRecord.table);
      await txn.delete(WorkoutCardioSetRecord.table);
      await txn.delete(WorkoutRecord.table);
      await txn.delete(WorkoutCardioSetExercise.table);
      await txn.delete(WorkoutCardioSet.table);
      await txn.delete(WorkoutSetExerciseOption.table);
      await txn.delete(WorkoutSetExercise.table);
      await txn.delete(WorkoutSet.table);
      await txn.delete(Workout.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(Exercise.table);
    });
  }

  Future<void> clearWorkoutPlanTables() async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete(WorkoutPlanWorkoutRecord.table);
      await txn.delete(WorkoutPlanDayRecord.table);
      await txn.delete(WorkoutPlanWeekRecord.table);
      await txn.delete(WorkoutPlanRecord.table);
      await txn.delete(WorkoutPlanWorkout.table);
      await txn.delete(WorkoutPlanDay.table);
      await txn.delete(WorkoutPlanWeek.table);
      await txn.delete(WorkoutPlan.table);
      await txn.delete(WorkoutRecord.table);
      await txn.delete(Workout.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(Exercise.table);
    });
  }

  Future<void> clearOnboardingTables() async {
    final database = await db;
    await database.transaction((txn) async {
      await txn.delete(WorkoutPlanWorkout.table);
      await txn.delete(WorkoutPlanDay.table);
      await txn.delete(WorkoutPlanWeek.table);
      await txn.delete(WorkoutPlan.table);
      await txn.delete(WorkoutSetExerciseOption.table);
      await txn.delete(WorkoutSetExercise.table);
      await txn.delete(WorkoutSet.table);
      await txn.delete(Workout.table);
      await txn.delete(ExerciseEquipment.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(Exercise.table);
      await txn.delete(Equipment.table);
      await txn.delete(RemindersConfig.table);
      await txn.delete(System.table);
      await txn.delete(Profile.table);
    });
  }

  Future<void> destroy() async {
    await DatabaseHelper().resetForTesting();

    if (_dbPath != null) {
      await deleteDatabase(_dbPath!);
    }

    if (_originalDatabasesPath != null) {
      await databaseFactory.setDatabasesPath(_originalDatabasesPath!);
    }

    if (_tempDir != null && await _tempDir!.exists()) {
      await _tempDir!.delete(recursive: true);
    }
  }
}
