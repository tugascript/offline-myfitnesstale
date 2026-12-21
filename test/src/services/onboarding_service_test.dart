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

import 'package:myfitnesstale/src/data/models/seeds/exercise_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/seed_asset_loader.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/seed_pack_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/inputs/onboarding_input.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/onboarding_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  const onboardingTables = [
    Profile.table,
    System.table,
    RemindersConfig.table,
    SeedPackRecord.table,
    Equipment.table,
    Exercise.table,
    StrengthExercise.table,
    CardioExercise.table,
    ExerciseEquipment.table,
    Workout.table,
    WorkoutSet.table,
    WorkoutSetExercise.table,
    WorkoutSetExerciseOption.table,
    WorkoutCardioSet.table,
    WorkoutPlan.table,
    WorkoutPlanWeek.table,
    WorkoutPlanDay.table,
    WorkoutPlanWorkout.table,
    Food.table,
    Recipe.table,
  ];

  final loader = BundleSeedAssetLoader();
  final birthday = DateTime(1992, 6, 15);
  final requestWithoutPacks = OnboardingInput(
    units: Units.metric,
    theme: ThemeType.system,
    name: 'Atomic Tester',
    height: 176,
    gender: Gender.other,
    birthday: birthday,
    seedPacks: const {},
    notificationsOn: true,
  );

  final requestWithAllPacks = OnboardingInput(
    units: Units.imperial,
    theme: ThemeType.dark,
    name: 'Seed Tester',
    height: 180,
    gender: Gender.male,
    birthday: birthday,
    seedPacks: SeedPack.all,
    notificationsOn: false,
  );

  Future<int> count(String table) async {
    final db = await testDatabase.db;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $table'),
        ) ??
        0;
  }

  Future<Map<String, int>> counts() async {
    return {for (final table in onboardingTables) table: await count(table)};
  }

  Future<void> expectEmptyOnboardingDatabase() async {
    expect(await counts(), {for (final table in onboardingTables) table: 0});
  }

  Future<void> expectAllSeedCounts() async {
    final equipmentBundle = await loader.loadEquipment();
    final exerciseBundle = await loader.loadExercises();
    final workoutBundle = await loader.loadWorkouts();
    final planBundle = await loader.loadWorkoutPlans();
    final foodBundle = await loader.loadFoods();
    final recipeBundle = await loader.loadRecipes();

    final strengthCount = exerciseBundle.items
        .whereType<StrengthExerciseSeedData>()
        .length;
    final cardioCount = exerciseBundle.items
        .whereType<CardioExerciseSeedData>()
        .length;

    expect(await count(Profile.table), 1);
    expect(await count(System.table), 1);
    expect(await count(RemindersConfig.table), 1);
    expect(await count(SeedPackRecord.table), 4);
    expect(await count(Equipment.table), equipmentBundle.items.length);
    expect(await count(Exercise.table), exerciseBundle.items.length);
    expect(await count(StrengthExercise.table), strengthCount);
    expect(await count(CardioExercise.table), cardioCount);
    expect(await count(Workout.table), workoutBundle.items.length);
    expect(await count(WorkoutPlan.table), planBundle.items.length);
    expect(await count(Food.table), foodBundle.items.length);
    expect(await count(Recipe.table), recipeBundle.items.length);
  }

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  test('commits core onboarding without any seed packs', () async {
    final result = await OnboardingRepository.create().onboard(
      requestWithoutPacks,
    );

    expect(result.isOk(), isTrue);
    expect(result.value.profile.name, 'Atomic Tester');
    expect(result.value.system.initialSetup, SetUpStatus.completed);
    expect(result.value.system.notificationsOn, isTrue);
    expect(result.value.remindersConfig.workoutsOn, isTrue);
    expect(result.value.remindersConfig.weightRecordsOn, isTrue);
    expect(await count(Profile.table), 1);
    expect(await count(System.table), 1);
    expect(await count(RemindersConfig.table), 1);
    expect(await count(SeedPackRecord.table), 0);
    expect(await count(Equipment.table), 0);
    expect(await count(Exercise.table), 0);
    expect(await count(Workout.table), 0);
    expect(await count(WorkoutPlan.table), 0);
    expect(await count(Food.table), 0);
    expect(await count(Recipe.table), 0);
    final db = await testDatabase.db;
    expect(
      System.fromMap((await db.query(System.table, limit: 1)).single)
          .initialSetup,
      SetUpStatus.completed,
    );
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  test('commits complete onboarding with all 4 seed packs', () async {
    final result = await OnboardingRepository.create().onboard(
      requestWithAllPacks,
    );

    expect(result.isOk(), isTrue);
    expect(result.value.system.initialSetup, SetUpStatus.completed);
    expect(result.value.seedPackStatuses.every((s) => s.isInstalled), isTrue);
    await expectAllSeedCounts();

    final db = await testDatabase.db;
    final seededStrengthWorkout = Workout.fromMap(
      (await db.query(
        Workout.table,
        where: '${WorkoutColumns.editorType.value} != ?',
        whereArgs: [EditorType.cardio.value],
        limit: 1,
      )).single,
    );
    final detailedWorkout = (await WorkoutRepository.create().getWorkout(
      seededStrengthWorkout.id!,
    )).value;
    expect(detailedWorkout.totalReps, seededStrengthWorkout.totalReps);
    expect(detailedWorkout.totalReps, greaterThan(0));
    expect(await count(WorkoutCardioSet.table), greaterThan(0));
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  for (final failureStage in OnboardingStage.values) {
    test('rolls back and retries after ${failureStage.name}', () async {
      var injected = false;
      final service = OnboardingRepository.create(
        afterStage: (stage) {
          if (stage == failureStage && !injected) {
            injected = true;
            throw StateError('Injected ${stage.name} failure');
          }
        },
      );

      final failure = await service.onboard(requestWithAllPacks);

      expect(failure.isErr(), isTrue);
      expect(failure.error.description, contains('No data was saved'));
      if (failureStage == OnboardingStage.recipes) {
        expect(failure.error.description, contains('recipes setup'));
      }
      await expectEmptyOnboardingDatabase();

      final retry = await service.onboard(requestWithAllPacks);

      expect(retry.isOk(), isTrue);
      await expectAllSeedCounts();
      expect(
        await (await testDatabase.db).rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
      );
    });
  }

  test('completed onboarding is idempotent', () async {
    final service = OnboardingRepository.create();
    final first = await service.onboard(requestWithAllPacks);
    expect(first.isOk(), isTrue);
    final originalCounts = await counts();

    final second = await service.onboard(
      OnboardingInput(
        units: Units.metric,
        theme: ThemeType.light,
        name: 'Ignored retry values',
        height: 150,
        gender: Gender.female,
        birthday: DateTime(2000),
        seedPacks: const {},
        notificationsOn: true,
      ),
    );

    expect(second.isOk(), isTrue);
    expect(second.value.profile.id, first.value.profile.id);
    expect(second.value.system.id, first.value.system.id);
    expect(second.value.remindersConfig.id, first.value.remindersConfig.id);
    expect(second.value.profile.name, requestWithAllPacks.name);
    expect(second.value.system.units, requestWithAllPacks.units);
    expect(await counts(), originalCounts);
  });

  test('rejects an inconsistent legacy database with reset guidance', () async {
    final db = await testDatabase.db;
    await db.insert(
      Equipment.table,
      Equipment.create(
        name: 'Partial legacy equipment',
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final result = await OnboardingRepository.create().onboard(
      requestWithoutPacks,
    );

    expect(result.isErr(), isTrue);
    expect(result.error.description, contains('Clear app data'));
    expect(result.error.description, contains('saved no data'));
    expect(await count(Equipment.table), 1);
    expect(await count(Profile.table), 0);
  });
}
