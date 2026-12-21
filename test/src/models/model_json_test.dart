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
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/day_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/seed_pack_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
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
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';

Map<String, dynamic> _encodeDecode(Map<String, dynamic> json) {
  return jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
}

void main() {
  const now = 1764840000;
  const video = VideoData(platform: VideoPlatform.youtube, uri: 'abc123');
  const picture = PictureData(storage: PictureStorage.files, uri: 'pic_1.jpg');
  const targetMuscles = TargetMuscles(
    primary: {Muscle.chest, Muscle.triceps},
    secondary: {Muscle.frontDelts},
  );
  const exerciseDifficulty = WorkoutSetExerciseDifficulty(
    value: 2,
    type: WorkoutSetExerciseDifficultyType.rir,
  );
  const micronutrients = Micronutrients(
    potassiumMg: 350,
    magnesiumMg: 40,
    vitaminCMg: 15,
  );

  group('JsonData value objects', () {
    test('round-trip toMap/fromMap and toJson/fromJson', () {
      expect(VideoData.fromMap(_encodeDecode(video.toMap())), video);
      expect(VideoData.fromJson(video.toJson()), video);

      expect(PictureData.fromMap(_encodeDecode(picture.toMap())), picture);
      expect(PictureData.fromJson(picture.toJson()), picture);

      expect(
        TargetMuscles.fromMap(_encodeDecode(targetMuscles.toMap())),
        targetMuscles,
      );
      expect(TargetMuscles.fromJson(targetMuscles.toJson()), targetMuscles);

      expect(
        WorkoutSetExerciseDifficulty.fromMap(
          _encodeDecode(exerciseDifficulty.toMap()),
        ),
        exerciseDifficulty,
      );
      expect(
        WorkoutSetExerciseDifficulty.fromJson(exerciseDifficulty.toJson()),
        exerciseDifficulty,
      );

      expect(
        Micronutrients.fromMap(_encodeDecode(micronutrients.toMap())),
        micronutrients,
      );
      expect(Micronutrients.fromJson(micronutrients.toJson()), micronutrients);
    });
  });

  group('SQLite model JSON serialization (all 38 models)', () {
    test('system & backup metadata models round-trip cleanly', () {
      const migration = Migration(
        id: 1,
        version: 1,
        name: 'initial_schema',
        status: MigrationStatus.applied,
        direction: MigrationDirection.up,
        appliedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      expect(Migration.fromJson(_encodeDecode(migration.toJson())), migration);

      const backupConfig = BackupConfig(
        id: 1,
        provider: BackupProvider.localFile,
        schedule: BackupSchedule.weekly,
        backupsOn: true,
        encrypted: false,
        createdAt: now,
        updatedAt: now,
      );
      final backupConfigJson = backupConfig.toJson();
      expect(backupConfigJson[BackupConfigColumns.backupsOn.value], isTrue);
      expect(backupConfigJson[BackupConfigColumns.encrypted.value], isFalse);
      expect(
        BackupConfig.fromJson(_encodeDecode(backupConfigJson)),
        backupConfig,
      );

      const backupPasskeys = BackupPasskeys(
        id: 1,
        passkey: 'hash',
        lastUsedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        BackupPasskeys.fromJson(_encodeDecode(backupPasskeys.toJson())),
        backupPasskeys,
      );

      const backup = Backup(
        id: 1,
        provider: BackupProvider.googleDrive,
        startedAt: now,
        finishedAt: now + 5,
        path: '/backups/b1.enc',
        encrypted: true,
        schemaVersion: 1,
        backupConfigId: 1,
        backupPasskeyId: 1,
        createdAt: now,
        updatedAt: now,
      );
      final backupJson = backup.toJson();
      expect(backupJson[BackupColumns.encrypted.value], isTrue);
      expect(Backup.fromJson(_encodeDecode(backupJson)), backup);
    });

    test('profile, system, reminders, weight & strength models round-trip', () {
      const profile = Profile(
        id: 1,
        name: 'Afonso',
        height: 180,
        gender: Gender.male,
        birthdate: 19950512,
        createdAt: now,
        updatedAt: now,
      );
      final decodedProfile = Profile.fromJson(_encodeDecode(profile.toJson()));
      expect(decodedProfile, profile);
      expect(decodedProfile.birthdate, profile.birthdate);

      const system = System(
        id: 1,
        theme: ThemeType.dark,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: true,
        profileId: 1,
        createdAt: now,
        updatedAt: now,
      );
      final systemJson = system.toJson();
      expect(systemJson[SystemColumns.notificationsOn.value], isTrue);
      expect(System.fromJson(_encodeDecode(systemJson)), system);

      const reminders = RemindersConfig(
        id: 1,
        workoutsOn: true,
        workoutsReminderTime: 480,
        weightRecordsOn: false,
        weightRecordsReminderTime: 10540,
        macroTrackingOn: true,
        macroTrackingReminderTime: 720,
        profileId: 1,
        createdAt: now,
        updatedAt: now,
      );
      final remindersJson = reminders.toJson();
      expect(remindersJson[RemindersConfigColumns.workoutsOn.value], isTrue);
      expect(
        remindersJson[RemindersConfigColumns.weightRecordsOn.value],
        isFalse,
      );
      expect(
        remindersJson[RemindersConfigColumns.macroTrackingOn.value],
        isTrue,
      );
      expect(RemindersConfig.fromJson(_encodeDecode(remindersJson)), reminders);

      const weightRecord = WeightRecord(
        id: 1,
        weight: 75400,
        fatPercentage: 1450,
        pictureUri: 'weight_1.jpg',
        recordDate: 20261204,
        weightGoalId: 2,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WeightRecord.fromJson(_encodeDecode(weightRecord.toJson())),
        weightRecord,
      );

      const weightGoal = WeightGoal(
        id: 2,
        targetWeight: 72000,
        targetFatPercentage: 1200,
        startDate: 20261201,
        completedAt: null,
        status: ProgressStatus.inProgress,
        phase: WeightGoalPhase.cut,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WeightGoal.fromJson(_encodeDecode(weightGoal.toJson())),
        weightGoal,
      );

      const strengthGoal = StrengthGoal(
        id: 1,
        name: '100kg Bench',
        targetReps: 5,
        targetWeight: 100000,
        targetMaxStrength: 112500,
        exerciseId: 1,
        status: ProgressStatus.inProgress,
        startDate: 20261201,
        completedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        StrengthGoal.fromJson(_encodeDecode(strengthGoal.toJson())),
        strengthGoal,
      );

      const cardioGoal = CardioGoal(
        id: 1,
        name: 'Sub-25 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: 2,
        status: ProgressStatus.inProgress,
        startDate: 20261201,
        completedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        CardioGoal.fromJson(_encodeDecode(cardioGoal.toJson())),
        cardioGoal,
      );
    });

    test('equipment and exercise domain models round-trip', () {
      const equipment = Equipment(
        id: 1,
        name: 'Barbell',
        picture: picture,
        rarity: EquipmentRarity.veryCommon,
        isFavorite: true,
        createdBy: CreatedBy.system,
        createdAt: now,
        updatedAt: now,
      );
      final equipmentJson = equipment.toJson();
      expect(equipmentJson[EquipmentColumns.isFavorite.value], isTrue);
      expect(equipmentJson[EquipmentColumns.picture.value], isA<Map>());
      expect(Equipment.fromJson(_encodeDecode(equipmentJson)), equipment);

      const exercise = Exercise(
        id: 1,
        name: 'Bench Press',
        description: 'Flat barbell bench press',
        picture: picture,
        video: video,
        type: ExerciseType.strength,
        isFavorite: true,
        difficulty: Difficulty.intermediate,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      final exerciseJson = exercise.toJson();
      expect(
        exerciseJson[ExerciseColumns.type.value],
        ExerciseType.strength.value,
      );
      expect(exerciseJson[ExerciseColumns.isFavorite.value], isTrue);
      expect(exerciseJson[ExerciseColumns.picture.value], isA<Map>());
      expect(exerciseJson[ExerciseColumns.video.value], isA<Map>());
      expect(Exercise.fromJson(_encodeDecode(exerciseJson)), exercise);

      const strengthExercise = StrengthExercise(
        id: 1,
        exerciseId: 1,
        muscleGroup: MuscleGroup.push,
        muscles: targetMuscles,
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      );
      final strengthExerciseJson = strengthExercise.toJson();
      expect(
        strengthExerciseJson[StrengthExerciseColumns.muscles.value],
        isA<Map>(),
      );
      expect(
        StrengthExercise.fromJson(_encodeDecode(strengthExerciseJson)),
        strengthExercise,
      );
      expect(
        StrengthExercise.fromJson({
          ...strengthExerciseJson,
          StrengthExerciseColumns.muscles.value: targetMuscles.toJson(),
        }),
        strengthExercise,
      );

      const cardioExercise = CardioExercise(
        id: 1,
        exerciseId: 2,
        defaultMode: CardioBaseMode.units,
        unitType: CardioUnitType.distance,
        unit: 'km',
        createdAt: now,
        updatedAt: now,
      );
      expect(
        CardioExercise.fromJson(_encodeDecode(cardioExercise.toJson())),
        cardioExercise,
      );

      const join = ExerciseEquipment(
        exerciseId: 1,
        equipmentId: 1,
        createdAt: now,
      );
      expect(join, isA<JoinModel>());
      expect(ExerciseEquipment.fromJson(_encodeDecode(join.toJson())), join);

      const exerciseRecord = ExerciseRecord(
        id: 1,
        exerciseId: 1,
        weight: 80000,
        reps: 8,
        maxStrength: 101333,
        picture: picture,
        video: video,
        recordDate: 20261204,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        ExerciseRecord.fromJson(_encodeDecode(exerciseRecord.toJson())),
        exerciseRecord,
      );
    });

    test('workout and workout record domain models round-trip', () {
      const workout = Workout(
        id: 1,
        name: 'Push Day',
        description: 'Upper body push',
        picture: picture,
        video: video,
        phase: WorkoutPhase.hypertrophy,
        muscleGroups: {MuscleGroup.push, MuscleGroup.core},
        muscles: targetMuscles,
        isFavorite: true,
        difficulty: Difficulty.intermediate,
        version: 2,
        totalSets: 3,
        totalReps: 30,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      final workoutJson = workout.toJson();
      expect(workoutJson[WorkoutColumns.isFavorite.value], isTrue);
      expect(workoutJson[WorkoutColumns.muscleGroups.value], isA<List>());
      expect(workoutJson[WorkoutColumns.muscles.value], isA<Map>());
      expect(Workout.fromJson(_encodeDecode(workoutJson)), workout);

      const workoutSet = WorkoutSet(
        id: 1,
        position: 1,
        workoutId: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        maxSets: 4,
        recommendedRestSecs: 90,
        maxRestSecs: 120,
        totalExercises: 2,
        totalReps: 20,
        workoutVersion: 2,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutSet.fromJson(_encodeDecode(workoutSet.toJson())),
        workoutSet,
      );

      const wse = WorkoutSetExercise(
        id: 1,
        workoutId: 1,
        workoutVersion: 2,
        workoutSetId: 1,
        exerciseId: 1,
        position: 1,
        minReps: 8,
        maxReps: 12,
        toMaxReps: false,
        difficulty: exerciseDifficulty,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      final wseJson = wse.toJson();
      expect(wseJson[WorkoutSetExerciseColumns.toMaxReps.value], isFalse);
      expect(wseJson[WorkoutSetExerciseColumns.difficulty.value], isA<Map>());
      expect(WorkoutSetExercise.fromJson(_encodeDecode(wseJson)), wse);

      const option = WorkoutSetExerciseOption(
        id: 1,
        workoutId: 1,
        workoutSetId: 1,
        workoutSetExerciseId: 1,
        workoutVersion: 2,
        exerciseId: 2,
        position: 1,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutSetExerciseOption.fromJson(_encodeDecode(option.toJson())),
        option,
      );

      const perSetTarget = WorkoutSetExerciseTarget(
        id: 1,
        workoutId: 1,
        workoutVersion: 2,
        workoutSetId: 1,
        workoutSetExerciseId: 1,
        exerciseId: 2,
        setNumber: 1,
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: now,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutSetExerciseTarget.fromJson(_encodeDecode(perSetTarget.toJson())),
        perSetTarget,
      );

      const defaultTarget = WorkoutSetExerciseTarget(
        id: 2,
        workoutId: 1,
        workoutVersion: 2,
        workoutSetId: 1,
        workoutSetExerciseId: 1,
        exerciseId: 2,
        targetReps: 12,
        targetWeight: 75000,
        effectiveFrom: now,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutSetExerciseTarget.fromJson(
          _encodeDecode(defaultTarget.toJson()),
        ),
        defaultTarget,
      );

      const cardioSet = WorkoutCardioSet(
        id: 1,
        position: 1,
        workoutId: 2,
        workoutVersion: 1,
        setType: CardioSetType.interval,
        restSecs: 60,
        rounds: 4,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutCardioSet.fromJson(_encodeDecode(cardioSet.toJson())),
        cardioSet,
      );

      const cardioSetExercise = WorkoutCardioSetExercise(
        id: 1,
        position: 1,
        workoutId: 2,
        workoutVersion: 1,
        workoutCardioSetId: 1,
        exerciseId: 2,
        restSecs: 30,
        mode: CardioBaseMode.time,
        quantity: 120,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutCardioSetExercise.fromJson(
          _encodeDecode(cardioSetExercise.toJson()),
        ),
        cardioSetExercise,
      );

      const workoutRecord = WorkoutRecord(
        id: 1,
        workoutId: 1,
        totalSets: 3,
        totalReps: 24,
        totalRestSecs: 180,
        totalVolume: 1920000,
        muscleGroups: {MuscleGroup.push},
        muscles: targetMuscles,
        currentSetPosition: 3,
        currentSetNumber: 3,
        currentExercisePosition: 1,
        version: 2,
        startedAt: now,
        status: ProgressStatus.completed,
        completedAt: now + 1800,
        droppedAt: null,
        createdAt: now,
        updatedAt: now + 1800,
      );
      expect(
        WorkoutRecord.fromJson(_encodeDecode(workoutRecord.toJson())),
        workoutRecord,
      );

      const workoutSetRecord = WorkoutSetRecord(
        id: 1,
        workoutSetId: 1,
        workoutRecordId: 1,
        setNumber: 1,
        startedAt: now,
        totalRestSecs: 90,
        completedAt: now + 120,
        createdAt: now,
        updatedAt: now + 120,
      );
      expect(
        WorkoutSetRecord.fromJson(_encodeDecode(workoutSetRecord.toJson())),
        workoutSetRecord,
      );

      const wser = WorkoutSetExerciseRecord(
        id: 1,
        workoutSetExerciseId: 1,
        workoutRecordId: 1,
        workoutSetRecordId: 1,
        exerciseId: 1,
        position: 1,
        reps: 8,
        weightGrams: 80000,
        difficulty: exerciseDifficulty,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutSetExerciseRecord.fromJson(_encodeDecode(wser.toJson())),
        wser,
      );

      const cardioSetRecord = WorkoutCardioSetRecord(
        id: 1,
        workoutCardioSetId: 1,
        workoutRecordId: 2,
        roundNumber: 1,
        startedAt: now,
        totalRestSecs: 60,
        completedAt: now + 300,
        createdAt: now,
        updatedAt: now + 300,
      );
      expect(
        WorkoutCardioSetRecord.fromJson(
          _encodeDecode(cardioSetRecord.toJson()),
        ),
        cardioSetRecord,
      );

      const cardioSetExerciseRecord = WorkoutCardioSetExerciseRecord(
        id: 1,
        workoutCardioSetExerciseId: 1,
        workoutRecordId: 2,
        workoutCardioSetRecordId: 1,
        exerciseId: 2,
        position: 1,
        mode: CardioBaseMode.time,
        quantity: 2,
        durationSecs: 120,
        restSecs: 30,
        rpe: 8,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutCardioSetExerciseRecord.fromJson(
          _encodeDecode(cardioSetExerciseRecord.toJson()),
        ),
        cardioSetExerciseRecord,
      );
    });

    test('workout plan and workout plan record domain models round-trip', () {
      const plan = WorkoutPlan(
        id: 1,
        name: 'PPL 4-Week',
        description: 'Strength & Hypertrophy',
        version: 1,
        totalWeeks: 4,
        totalDays: 12,
        totalWorkouts: 12,
        scheduleType: WorkoutPlanScheduleType.moving,
        isFavorite: false,
        picture: picture,
        video: video,
        difficulty: Difficulty.intermediate,
        createdBy: CreatedBy.system,
        createdAt: now,
        updatedAt: now,
      );
      final planMap = plan.toMap();
      expect(planMap[WorkoutPlanColumns.picture.value], isA<String>());
      expect(planMap[WorkoutPlanColumns.video.value], isA<String>());
      expect(
        planMap[WorkoutPlanColumns.scheduleType.value],
        WorkoutPlanScheduleType.moving.value,
      );
      expect(WorkoutPlan.fromMap(planMap), plan);
      expect(WorkoutPlan.fromJson(_encodeDecode(plan.toJson())), plan);
      final legacyPlanJson = Map<String, dynamic>.from(plan.toJson())
        ..remove(WorkoutPlanColumns.scheduleType.value);
      expect(
        WorkoutPlan.fromJson(legacyPlanJson).scheduleType,
        WorkoutPlanScheduleType.fixed,
      );

      const week = WorkoutPlanWeek(
        id: 1,
        workoutPlanId: 1,
        planVersion: 1,
        startWeek: 1,
        endWeek: 4,
        phase: WorkoutPhase.hypertrophy,
        totalDays: 3,
        totalWorkouts: 3,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        createdBy: CreatedBy.system,
        createdAt: now,
        updatedAt: now,
      );
      expect(WorkoutPlanWeek.fromJson(_encodeDecode(week.toJson())), week);

      const day = WorkoutPlanDay(
        id: 1,
        workoutPlanId: 1,
        workoutPlanWeekId: 1,
        planVersion: 1,
        day: 1,
        totalWorkouts: 1,
        isRestDay: false,
        isOptional: true,
        createdBy: CreatedBy.system,
        createdAt: now,
        updatedAt: now,
      );
      final dayJson = day.toJson();
      expect(dayJson[WorkoutPlanDayColumns.isRestDay.value], isFalse);
      expect(dayJson[WorkoutPlanDayColumns.isOptional.value], isTrue);
      expect(WorkoutPlanDay.fromJson(_encodeDecode(dayJson)), day);
      final legacyDayJson = Map<String, dynamic>.from(dayJson)
        ..remove(WorkoutPlanDayColumns.isOptional.value);
      expect(WorkoutPlanDay.fromJson(legacyDayJson).isOptional, isFalse);

      const planWorkout = WorkoutPlanWorkout(
        id: 1,
        position: 1,
        timeOfDay: WorkoutTimeOfDay.morning,
        workoutPlanId: 1,
        workoutPlanWeekId: 1,
        workoutPlanDayId: 1,
        planVersion: 1,
        workoutId: 1,
        isOptional: true,
        createdBy: CreatedBy.system,
        createdAt: now,
        updatedAt: now,
      );
      final planWorkoutJson = planWorkout.toJson();
      expect(
        planWorkoutJson[WorkoutPlanWorkoutColumns.isOptional.value],
        isTrue,
      );
      expect(
        WorkoutPlanWorkout.fromJson(_encodeDecode(planWorkoutJson)),
        planWorkout,
      );
      final legacyPlanWorkoutJson = Map<String, dynamic>.from(planWorkoutJson)
        ..remove(WorkoutPlanWorkoutColumns.isOptional.value);
      expect(
        WorkoutPlanWorkout.fromJson(legacyPlanWorkoutJson).isOptional,
        isFalse,
      );

      const planRecord = WorkoutPlanRecord(
        id: 1,
        workoutPlanId: 1,
        workoutPlanVersion: 1,
        status: ProgressStatus.inProgress,
        startedAt: now,
        currentWeek: 1,
        currentDay: 1,
        currentWorkoutPosition: 1,
        completedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutPlanRecord.fromJson(_encodeDecode(planRecord.toJson())),
        planRecord,
      );

      const weekRecord = WorkoutPlanWeekRecord(
        id: 1,
        workoutPlanRecordId: 1,
        workoutPlanWeekId: 1,
        week: 1,
        status: ProgressStatus.inProgress,
        currentDay: 1,
        completedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutPlanWeekRecord.fromJson(_encodeDecode(weekRecord.toJson())),
        weekRecord,
      );

      const dayRecord = WorkoutPlanDayRecord(
        id: 1,
        workoutPlanRecordId: 1,
        workoutPlanWeekRecordId: 1,
        workoutPlanDayId: 1,
        day: 1,
        week: 1,
        status: ProgressStatus.inProgress,
        currentWorkoutPosition: 1,
        completedAt: null,
        createdAt: now,
        updatedAt: now,
      );
      expect(
        WorkoutPlanDayRecord.fromJson(_encodeDecode(dayRecord.toJson())),
        dayRecord,
      );

      const planWorkoutRecord = WorkoutPlanWorkoutRecord(
        id: 1,
        workoutPlanRecordId: 1,
        workoutPlanWeekRecordId: 1,
        workoutPlanDayRecordId: 1,
        workoutPlanWorkoutId: 1,
        workoutRecordId: 1,
        position: 1,
        startedAt: now,
        status: ProgressStatus.completed,
        completedAt: now + 1800,
        createdAt: now,
        updatedAt: now + 1800,
      );
      expect(
        WorkoutPlanWorkoutRecord.fromJson(
          _encodeDecode(planWorkoutRecord.toJson()),
        ),
        planWorkoutRecord,
      );
    });

    test('nutrition, macro goals, and meal log models round-trip', () {
      const food = Food(
        id: 1,
        name: 'Chicken Breast',
        category: FoodCategory.meatAndPoultry,
        brand: 'Local Farm',
        barcode: '1234567890',
        servingSizeBaseGrams: 100,
        caloriesBase: 165,
        proteinBase: 31,
        carbsBase: 0,
        fatBase: 36,
        fiberBase: 0,
        sodiumBase: 74,
        micros: micronutrients,
        isFavorite: true,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      final foodJson = food.toJson();
      expect(foodJson[FoodColumns.isFavorite.value], isTrue);
      expect(foodJson[FoodColumns.micros.value], isA<Map>());
      expect(Food.fromJson(_encodeDecode(foodJson)), food);

      const portion = FoodPortion(
        id: 1,
        foodId: 1,
        portionName: '1 breast',
        gramWeight: 150,
        createdAt: now,
        updatedAt: now,
      );
      expect(FoodPortion.fromJson(_encodeDecode(portion.toJson())), portion);

      const recipe = Recipe(
        id: 1,
        name: 'Chicken Bowl',
        description: 'High protein bowl',
        servingsYield: 2,
        servingCalories: 450,
        servingProtein: 425,
        servingCarbs: 450,
        servingFat: 100,
        servingMicros: micronutrients,
        isFavorite: false,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      final recipeJson = recipe.toJson();
      expect(recipeJson[RecipeColumns.isFavorite.value], isFalse);
      expect(recipeJson[RecipeColumns.servingMicros.value], isA<Map>());
      expect(Recipe.fromJson(_encodeDecode(recipeJson)), recipe);

      const recipeItem = RecipeItem(
        id: 1,
        recipeId: 1,
        foodId: 1,
        portionId: 1,
        amount: 150,
        totalCalories: 371,
        totalProtein: 698,
        totalCarbs: 0,
        totalFat: 81,
        totalFiber: 0,
        totalMicros: micronutrients,
        createdAt: now,
        updatedAt: now,
      );
      final recipeItemJson = recipeItem.toJson();
      expect(recipeItemJson[RecipeItemColumns.totalMicros.value], isA<Map>());
      expect(RecipeItem.fromJson(_encodeDecode(recipeItemJson)), recipeItem);

      const weekGoal = WeekMacroGoal(
        id: 1,
        name: 'Lean Cut',
        totalTargetCalories: 15400,
        totalTargetProtein: 1120,
        totalTargetCarbs: 1400,
        totalTargetFat: 490,
        totalTargetFiber: 210,
        totalTargetSodium: 14000,
        totalTargetWaterIntakeMl: 17500,
        goalType: MacroGoalType.calorieCycling,
        isActive: true,
        phase: WeightGoalPhase.cut,
        createdAt: now,
        updatedAt: now,
      );
      final weekGoalJson = weekGoal.toJson();
      expect(weekGoalJson[WeekMacroGoalColumns.isActive.value], isTrue);
      expect(WeekMacroGoal.fromJson(_encodeDecode(weekGoalJson)), weekGoal);

      const dayGoal = DayMacroGoal(
        id: 1,
        weekMacroGoalId: 1,
        days: [DayOfWeek.monday, DayOfWeek.wednesday, DayOfWeek.friday],
        name: 'Training Days',
        targetCalories: 2400,
        targetProtein: 170,
        targetCarbs: 260,
        targetFat: 70,
        targetFiber: 32,
        targetSodium: 2200,
        targetWaterIntakeMl: 3000,
        isActive: true,
        phase: WeightGoalPhase.cut,
        createdAt: now,
        updatedAt: now,
      );
      final dayGoalJson = dayGoal.toJson();
      expect(dayGoalJson[DayMacroGoalColumns.days.value], [1, 3, 5]);
      expect(dayGoalJson[DayMacroGoalColumns.isActive.value], isTrue);
      expect(DayMacroGoal.fromJson(_encodeDecode(dayGoalJson)), dayGoal);

      const dailyLog = DailyNutritionLog(
        id: 1,
        date: 20261204,
        waterIntakeMl: 2500,
        notes: 'Hit protein target',
        createdAt: now,
        updatedAt: now,
      );
      expect(
        DailyNutritionLog.fromJson(_encodeDecode(dailyLog.toJson())),
        dailyLog,
      );

      const mealLog = MealLog(
        id: 1,
        dailyLogId: 1,
        mealType: MealType.lunch,
        recipeId: 1,
        logTime: 780,
        totalCalories: 450,
        totalProtein: 425,
        totalCarbs: 450,
        totalFat: 100,
        totalFiber: 50,
        createdAt: now,
        updatedAt: now,
      );
      expect(MealLog.fromJson(_encodeDecode(mealLog.toJson())), mealLog);

      const mealLogItem = MealLogItem(
        id: 1,
        mealLogId: 1,
        foodId: 1,
        portionId: 1,
        amount: 100,
        loggedFoodName: 'Chicken Breast',
        loggedCalories: 248,
        loggedProtein: 465,
        loggedCarbs: 0,
        loggedFat: 54,
        loggedMicros: micronutrients,
        createdAt: now,
        updatedAt: now,
      );
      final mealLogItemJson = mealLogItem.toJson();
      expect(
        mealLogItemJson[MealLogItemColumns.loggedMicros.value],
        isA<Map>(),
      );
      expect(MealLogItem.fromJson(_encodeDecode(mealLogItemJson)), mealLogItem);
    });

    test('Micronutrients arithmetic helpers handle nulls, scaling, sum, subtract, and divide', () {
      const empty = Micronutrients();
      expect(empty.isEmpty, isTrue);
      expect(empty.isNotEmpty, isFalse);
      expect(empty.nonEmptyOrNull, isNull);
      expect(empty.scale(2), isNull);
      expect(empty.divide(2), isNull);

      const a = Micronutrients(potassiumMg: 200, ironMg: 3, vitaminCMg: 15);
      const b = Micronutrients(potassiumMg: 100, calciumMg: 80);

      final summed = a.sum(b);
      expect(summed.potassiumMg, 300);
      expect(summed.ironMg, 3);
      expect(summed.calciumMg, 80);
      expect(summed.vitaminCMg, 15);
      expect(summed.zincMg, isNull);

      expect(Micronutrients.sumAll([null, empty, a, b]), summed);
      expect(Micronutrients.sumAll([null, empty]), isNull);

      final divided = summed.divide(2);
      expect(divided?.potassiumMg, 150);
      expect(divided?.ironMg, 2);
      expect(divided?.calciumMg, 40);
      expect(divided?.vitaminCMg, 8);
      expect(divided?.zincMg, isNull);

      // Direct division avoids float rounding drift (7 / 14 == 0.5 -> 1).
      const halfEdge = Micronutrients(vitaminDIu: 7);
      expect(halfEdge.divide(14)?.vitaminDIu, 1);

      expect(
        a.scale(1.5),
        const Micronutrients(potassiumMg: 300, ironMg: 5, vitaminCMg: 23),
      );
      expect(a.scale(0), isNull);
      expect(a.scale(-1), isNull);

      final subtracted = summed.subtract(a);
      expect(subtracted, b);
      expect(summed.subtract(summed), isNull);
      expect(
        a.subtract(const Micronutrients(potassiumMg: 500)),
        const Micronutrients(ironMg: 3, vitaminCMg: 15),
      );
    });
  });

  group('SeedPackRecord JSON & map serialization', () {
    test('round-trips toMap/fromMap and toJson/fromJson including source', () {
      const record = SeedPackRecord(
        id: 7,
        packKey: SeedPack.fitnessLibrary,
        version: 2,
        source: SeedSource.localJson,
        installedAt: 1764840000,
        createdAt: 1764840000,
        updatedAt: 1764840000,
      );

      expect(SeedPackRecord.fromMap(record.toMap()), record);
      final decoded =
          jsonDecode(jsonEncode(record.toJson())) as Map<String, dynamic>;
      expect(SeedPackRecord.fromJson(decoded), record);
    });

    test('defaults source to localJson when omitted from map or json', () {
      final legacyMap = <String, Object?>{
        SeedPackColumns.id.value: 3,
        SeedPackColumns.packKey.value: SeedPack.foods.value,
        SeedPackColumns.version.value: 1,
        SeedPackColumns.installedAt.value: 1764840000,
        SeedPackColumns.createdAt.value: 1764840000,
        SeedPackColumns.updatedAt.value: 1764840000,
      };
      final fromMap = SeedPackRecord.fromMap(legacyMap);
      expect(fromMap.source, SeedSource.localJson);
      expect(fromMap.packKey, SeedPack.foods);
    });
  });
}
