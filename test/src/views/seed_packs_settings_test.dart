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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/seed_pack_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/seeds/dtos/seed_pack_status_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/onboarding_form.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/seed_packs_settings_config.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();

  setUp(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    await testDatabase.destroy();
  });

  testWidgets('OnboardingForm enforces seed pack dependencies', (tester) async {
    final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
    addTearDown(cubit.close);

    Set<SeedPack>? submittedPacks;
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OnboardingForm(
                initialUnits: Units.metric,
                initialThemeMode: ThemeType.system,
                initialName: 'Seed User',
                initialHeight: 175,
                initialGender: Gender.other,
                initialBirthday: DateTime(1990),
                initialSeedPacks: SeedPack.all,
                initialNotificationsOn: false,
                submitButtonLabel: 'Get started',
                isLoading: false,
                onSubmit:
                    ({
                      required units,
                      required theme,
                      required name,
                      required height,
                      required gender,
                      required birthday,
                      required seedPacks,
                      required notificationsOn,
                    }) {
                      submittedPacks = seedPacks;
                    },
              ),
            ),
          ),
        ),
      ),
    );

    final fitnessFinder = find.byKey(
      const ValueKey('onboarding-seed-fitness-library'),
    );
    final workoutsFinder = find.byKey(
      const ValueKey('onboarding-seed-workouts-and-plans'),
    );
    final foodsFinder = find.byKey(const ValueKey('onboarding-seed-foods'));
    final recipesFinder = find.byKey(const ValueKey('onboarding-seed-recipes'));

    // All 4 enabled by default.
    expect(tester.widget<AppSwitchTile>(fitnessFinder).value, isTrue);
    expect(tester.widget<AppSwitchTile>(workoutsFinder).value, isTrue);
    expect(tester.widget<AppSwitchTile>(foodsFinder).value, isTrue);
    expect(tester.widget<AppSwitchTile>(recipesFinder).value, isTrue);

    // Turning off Fitness Library also turns off Workouts & Plans.
    await tester.ensureVisible(fitnessFinder);
    await tester.tap(fitnessFinder);
    await tester.pump();
    expect(tester.widget<AppSwitchTile>(fitnessFinder).value, isFalse);
    expect(tester.widget<AppSwitchTile>(workoutsFinder).value, isFalse);

    // Turning on Workouts & Plans auto-enables Fitness Library.
    await tester.ensureVisible(workoutsFinder);
    await tester.tap(workoutsFinder);
    await tester.pump();
    expect(tester.widget<AppSwitchTile>(fitnessFinder).value, isTrue);
    expect(tester.widget<AppSwitchTile>(workoutsFinder).value, isTrue);

    // Turning off Foods also turns off Meals & Recipes.
    await tester.ensureVisible(foodsFinder);
    await tester.tap(foodsFinder);
    await tester.pump();
    expect(tester.widget<AppSwitchTile>(foodsFinder).value, isFalse);
    expect(tester.widget<AppSwitchTile>(recipesFinder).value, isFalse);

    await tester.ensureVisible(find.byKey(const ValueKey('onboarding-submit')));
    await tester.tap(find.byKey(const ValueKey('onboarding-submit')));
    await tester.pump();

    expect(submittedPacks, {
      SeedPack.fitnessLibrary,
      SeedPack.workoutsAndPlans,
    });
  });

  testWidgets(
    'SeedPacksSettingsConfig renders at 320px width and 200% text scale without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
      addTearDown(cubit.close);

      const statuses = [
        SeedPackStatusDto(
          pack: SeedPack.fitnessLibrary,
          latestVersion: 1,
          installedVersion: 1,
          source: SeedSource.localJson,
          installedAt: 1764840000,
        ),
        SeedPackStatusDto(pack: SeedPack.workoutsAndPlans, latestVersion: 1),
        SeedPackStatusDto(pack: SeedPack.foods, latestVersion: 1),
        SeedPackStatusDto(pack: SeedPack.recipes, latestVersion: 1),
      ];

      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 900),
                textScaler: TextScaler.linear(2.0),
              ),
              child: const Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: SeedPacksSettingsConfig(
                      seedPackStatuses: statuses,
                      installingSeedPack: null,
                      isLoading: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('settings-installed-seed-fitness_library')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-install-seed-workouts_and_plans')),
        findsOneWidget,
      );
      expect(find.text('Also installs Foods'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping Install in SeedPacksSettingsConfig installs pack + dependency, refreshes cubits, and shows success snackbar',
    (tester) async {
      final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
      final foodCubit = FoodCubit(foodRepository: FoodRepository.create());
      final recipeCubit = RecipeCubit(
        recipeRepository: RecipeRepository.create(),
      );
      addTearDown(cubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.runAsync(() async {
        await cubit.onboardProfile(
          units: Units.metric,
          theme: ThemeType.system,
          name: 'Installer User',
          height: 175,
          gender: Gender.other,
          birthday: DateTime(1990),
          seedPacks: const {},
          notificationsOn: false,
        );
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider.value(value: foodCubit),
            BlocProvider.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: BlocBuilder<ProfileCubit, ProfileState>(
                bloc: cubit,
                builder: (context, state) {
                  return SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: SeedPacksSettingsConfig(
                        seedPackStatuses: state.seedPackStatuses,
                        installingSeedPack: state.installingSeedPack,
                        isLoading: state.isLoading,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final installRecipes = find.byKey(
        const ValueKey('settings-install-seed-recipes'),
      );
      expect(installRecipes, findsOneWidget);
      await tester.ensureVisible(installRecipes);
      final button = tester.widget<AppOutlinedButton>(installRecipes);
      await tester.runAsync(() async {
        final doneFuture = cubit.stream
            .firstWhere(
              (s) =>
                  s.installingSeedPack == null &&
                  s.seedPackStatuses.any(
                    (p) => p.pack == SeedPack.recipes && p.isInstalled,
                  ),
            )
            .timeout(const Duration(seconds: 10));
        final foodsRefreshed = foodCubit.stream
            .firstWhere((s) => s.foods.isNotEmpty)
            .timeout(const Duration(seconds: 10));
        final recipesRefreshed = recipeCubit.stream
            .firstWhere((s) => s.recipes.isNotEmpty)
            .timeout(const Duration(seconds: 10));

        button.onPressed!.call();
        await Future.wait([doneFuture, foodsRefreshed, recipesRefreshed]);
      });
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-installed-seed-foods')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-installed-seed-recipes')),
        findsOneWidget,
      );
      expect(
        find.text('Installed Meals & Recipes starter pack'),
        findsOneWidget,
      );

      await tester.runAsync(() async {
        final db = await testDatabase.db;
        expect(
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${Food.table}'),
          ),
          greaterThanOrEqualTo(120),
        );
        expect(
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${Recipe.table}'),
          ),
          greaterThanOrEqualTo(15),
        );
        expect(
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${SeedPackRecord.table}'),
          ),
          2,
        );
      });
    },
  );

  test(
    'ProfileCubit.installSeedPack guards missing system and concurrent calls',
    () async {
      final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
      addTearDown(cubit.close);

      // Returns skipped when system is not yet loaded.
      expect(
        await cubit.installSeedPack(SeedPack.foods),
        SeedPackInstallOutcome.skipped,
      );

      await cubit.onboardProfile(
        units: Units.metric,
        theme: ThemeType.system,
        name: 'Concurrency User',
        height: 175,
        gender: Gender.other,
        birthday: DateTime(1990),
        seedPacks: const {},
        notificationsOn: false,
      );

      final firstCall = cubit.installSeedPack(SeedPack.foods);
      final secondCall = cubit.installSeedPack(SeedPack.foods);
      final results = await Future.wait([firstCall, secondCall]);
      expect(results, [
        SeedPackInstallOutcome.installed,
        SeedPackInstallOutcome.skipped,
      ]);
    },
  );

  testWidgets(
    'shows Update button when installed pack version is older than latestVersion',
    (tester) async {
      final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
      addTearDown(cubit.close);

      const statuses = [
        SeedPackStatusDto(
          pack: SeedPack.fitnessLibrary,
          latestVersion: 2,
          installedVersion: 1,
          source: SeedSource.localJson,
          installedAt: 1764840000,
        ),
      ];

      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: const MaterialApp(
            home: Scaffold(
              body: SeedPacksSettingsConfig(
                seedPackStatuses: statuses,
                installingSeedPack: null,
                isLoading: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-installed-seed-fitness_library')),
        findsNothing,
      );
      final updateButton = find.byKey(
        const ValueKey('settings-install-seed-fitness_library'),
      );
      expect(updateButton, findsOneWidget);
      expect(tester.widget<AppOutlinedButton>(updateButton).label, 'Update');
    },
  );

  testWidgets(
    'unmounting SeedPacksSettingsConfig during install still refreshes affected cubits',
    (tester) async {
      final cubit = ProfileCubit(profileRepository: ProfileRepository.create());
      final foodCubit = FoodCubit(foodRepository: FoodRepository.create());
      final recipeCubit = RecipeCubit(
        recipeRepository: RecipeRepository.create(),
      );
      addTearDown(cubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await tester.runAsync(() async {
        await cubit.onboardProfile(
          units: Units.metric,
          theme: ThemeType.system,
          name: 'Unmount User',
          height: 175,
          gender: Gender.other,
          birthday: DateTime(1990),
          seedPacks: const {},
          notificationsOn: false,
        );
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider.value(value: foodCubit),
            BlocProvider.value(value: recipeCubit),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SeedPacksSettingsConfig(
                seedPackStatuses: cubit.state.seedPackStatuses,
                installingSeedPack: null,
                isLoading: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = tester.widget<AppOutlinedButton>(
        find.byKey(const ValueKey('settings-install-seed-recipes')),
      );
      await tester.runAsync(() async {
        final foodsRefreshed = foodCubit.stream
            .firstWhere((s) => s.foods.isNotEmpty)
            .timeout(const Duration(seconds: 10));
        final recipesRefreshed = recipeCubit.stream
            .firstWhere((s) => s.recipes.isNotEmpty)
            .timeout(const Duration(seconds: 10));

        button.onPressed!.call();
        // Immediately unmount SeedPacksSettingsConfig while install is in flight.
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        );
        await Future.wait([foodsRefreshed, recipesRefreshed]);
      });

      expect(tester.takeException(), isNull);
      expect(foodCubit.state.foods, isNotEmpty);
      expect(recipeCubit.state.recipes, isNotEmpty);
    },
  );

  test(
    'refreshAfterSeedInstall preserves active filters across affected cubits',
    () async {
      final exerciseCubit = ExerciseCubit(
        exerciseRepository: ExerciseRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      final workoutPlanCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final foodCubit = FoodCubit(foodRepository: FoodRepository.create());
      final recipeCubit = RecipeCubit(
        recipeRepository: RecipeRepository.create(),
      );
      addTearDown(exerciseCubit.close);
      addTearDown(workoutCubit.close);
      addTearDown(workoutPlanCubit.close);
      addTearDown(foodCubit.close);
      addTearDown(recipeCubit.close);

      await exerciseCubit.getExercises(type: ExerciseType.cardio);
      await workoutCubit.getWorkouts(type: ExerciseType.cardio);
      await workoutPlanCubit.getWorkoutPlans(name: 'PHUL', isFavorite: true);
      await foodCubit.getFoods(
        search: 'Oats',
        category: FoodCategory.grainsAndCereals,
        isFavorite: true,
      );
      await recipeCubit.getRecipes(search: 'Toast', isFavorite: true);

      await exerciseCubit.refreshAfterSeedInstall();
      await workoutCubit.refreshAfterSeedInstall();
      await workoutPlanCubit.refreshAfterSeedInstall();
      await foodCubit.refreshAfterSeedInstall();
      await recipeCubit.refreshAfterSeedInstall();

      expect(exerciseCubit.state.exercisePagination.type, ExerciseType.cardio);
      expect(workoutCubit.state.pagination.type, ExerciseType.cardio);
      expect(workoutPlanCubit.state.pagination.name, 'PHUL');
      expect(workoutPlanCubit.state.pagination.isFavorite, isTrue);
      expect(foodCubit.state.foodPagination.name, 'Oats');
      expect(
        foodCubit.state.foodPagination.category,
        FoodCategory.grainsAndCereals,
      );
      expect(foodCubit.state.foodPagination.isFavorite, isTrue);
      expect(recipeCubit.state.recipePagination.search, 'Toast');
      expect(recipeCubit.state.recipePagination.isFavorite, isTrue);
    },
  );
}
