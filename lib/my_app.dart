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
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'src/data/repositories/backup/backup_repository.dart';
import 'src/data/repositories/core/editor_draft_repository.dart';
import 'src/data/repositories/exercises/exercise_record_repository.dart';
import 'src/data/repositories/exercises/exercise_repository.dart';
import 'src/data/repositories/foods/food_repository.dart';
import 'src/data/repositories/macros/macro_tracking_repository.dart';
import 'src/data/repositories/onboarding/onboarding_repository.dart';
import 'src/data/repositories/profile/profile_repository.dart';
import 'src/data/repositories/recipes/recipe_repository.dart';
import 'src/data/repositories/seeds/seed_repository.dart';
import 'src/data/repositories/weight/weight_record_repository.dart';
import 'src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'src/data/repositories/workouts/workout_record_repository.dart';
import 'src/data/repositories/workouts/workout_repository.dart';
import 'src/data/services/notifications/local_notifications_service.dart';
import 'src/routing/app_router.dart';
import 'src/routing/routes.dart';
import 'src/ui/core/design_system/design_system.dart';
import 'src/ui/core/themes/theme_generator.dart';
import 'src/ui/core/view_models/editor_draft_cubit.dart';
import 'src/ui/exercises/view_models/exercise_cubit.dart';
import 'src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'src/ui/foods/view_models/food_cubit.dart';
import 'src/ui/home/view_models/backup_cubit.dart';
import 'src/ui/home/view_models/crash_logs_cubit.dart';
import 'src/ui/home/view_models/profile_cubit.dart';
import 'src/ui/home/view_models/states/profile_state.dart';
import 'src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'src/ui/recipes/view_models/recipe_cubit.dart';
import 'src/ui/weight/view_models/weight_record_cubit.dart';
import 'src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'src/ui/workouts/view_models/active_workout_cubit.dart';
import 'src/ui/workouts/view_models/training_analytics_cubit.dart';
import 'src/ui/workouts/view_models/workout_cubit.dart';
import 'src/ui/workouts/view_models/workout_record_cubit.dart';

class MyApp extends StatelessWidget {
  final RouterConfig<Object>? routerConfig;
  final LocalNotificationsService? localNotificationsService;
  final BackupRepository? backupRepository;

  const MyApp({
    super.key,
    this.routerConfig,
    this.localNotificationsService,
    this.backupRepository,
  });

  @override
  Widget build(BuildContext context) {
    GoogleFonts.config.allowRuntimeFetching = false;

    final notificationsService =
        localNotificationsService ?? LocalNotificationsService.create();
    final resolvedBackupRepository =
        backupRepository ?? BackupRepository.create();
    final profileRepository = ProfileRepository.create(
      null,
      notificationsService,
    );
    final exerciseRepository = ExerciseRepository.create();
    final exerciseRecordRepository = ExerciseRecordRepository.create();
    final weightRecordRepository = WeightRecordRepository.create();
    final workoutRepository = WorkoutRepository.create();
    final workoutRecordRepository = WorkoutRecordRepository.create();
    final workoutPlanRepository = WorkoutPlanRepository.create();
    final workoutPlanRecordRepository = WorkoutPlanRecordRepository.create();
    final foodRepository = FoodRepository.create();
    final recipeRepository = RecipeRepository.create();
    final macroTrackingRepository = MacroTrackingRepository.create();
    final editorDraftRepository = EditorDraftRepository();
    final seedRepository = SeedRepository.create(
      exerciseRepository: exerciseRepository,
      workoutRepository: workoutRepository,
      workoutPlanRepository: workoutPlanRepository,
      foodRepository: foodRepository,
      recipeRepository: recipeRepository,
    );
    final onboardingRepository = OnboardingRepository.create(
      profileService: profileRepository,
      seedRepository: seedRepository,
    );

    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileCubit>(
          create: (BuildContext context) => ProfileCubit(
            profileRepository: profileRepository,
            onboardingService: onboardingRepository,
            seedRepository: seedRepository,
          )..loadInitialData(),
          lazy: false,
        ),
        BlocProvider<BackupCubit>(
          create: (BuildContext context) =>
              BackupCubit(backupRepository: resolvedBackupRepository),
        ),
        BlocProvider<ExerciseCubit>(
          create: (BuildContext context) =>
              ExerciseCubit(exerciseRepository: exerciseRepository),
        ),
        BlocProvider<ExerciseRecordCubit>(
          create: (BuildContext context) => ExerciseRecordCubit(
            exerciseRecordRepository: exerciseRecordRepository,
          ),
        ),
        BlocProvider<WeightRecordCubit>(
          create: (BuildContext context) =>
              WeightRecordCubit(weightRecordRepository: weightRecordRepository),
        ),
        BlocProvider<WorkoutCubit>(
          create: (BuildContext context) =>
              WorkoutCubit(workoutRepository: workoutRepository),
        ),
        BlocProvider<WorkoutRecordCubit>(
          create: (BuildContext context) => WorkoutRecordCubit(
            workoutRecordRepository: workoutRecordRepository,
          ),
        ),
        BlocProvider<TrainingAnalyticsCubit>(
          create: (BuildContext context) => TrainingAnalyticsCubit(
            workoutRecordRepository: workoutRecordRepository,
          ),
        ),
        BlocProvider<CrashLogsCubit>(
          create: (BuildContext context) => CrashLogsCubit(),
        ),
        BlocProvider<WorkoutPlanCubit>(
          create: (BuildContext context) =>
              WorkoutPlanCubit(workoutPlanRepository: workoutPlanRepository),
        ),
        BlocProvider<WorkoutPlanRecordCubit>(
          create: (BuildContext context) => WorkoutPlanRecordCubit(
            workoutPlanRecordRepository: workoutPlanRecordRepository,
            workoutPlanRepository: workoutPlanRepository,
            workoutRecordRepository: workoutRecordRepository,
          ),
        ),
        BlocProvider<ActiveWorkoutCubit>(
          create: (BuildContext context) => ActiveWorkoutCubit(
            workoutRepository: workoutRepository,
            workoutRecordRepository: workoutRecordRepository,
            workoutPlanRecordRepository: workoutPlanRecordRepository,
          ),
        ),
        BlocProvider<FoodCubit>(
          create: (BuildContext context) =>
              FoodCubit(foodRepository: foodRepository),
        ),
        BlocProvider<RecipeCubit>(
          create: (BuildContext context) =>
              RecipeCubit(recipeRepository: recipeRepository),
        ),
        BlocProvider<MacroTrackingCubit>(
          create: (BuildContext context) => MacroTrackingCubit(
            macroTrackingRepository: macroTrackingRepository,
          ),
        ),
        BlocProvider<EditorDraftCubit>(
          create: (BuildContext context) =>
              EditorDraftCubit(editorDraftRepository),
        ),
      ],
      child: BlocBuilder<ProfileCubit, ProfileState>(
        buildWhen: (previous, current) {
          return previous.system?.theme != current.system?.theme;
        },
        builder: (context, state) {
          return MaterialApp.router(
            title: 'My Fitness Tale',
            theme: ThemeGenerator.themeFromContext(
              context,
              themeOverride: state.system?.theme,
            ),
            routerConfig: routerConfig ?? AppRouter.router,
            builder: (context, child) {
              final screenSize = AppScreenSize.fromWidth(
                MediaQuery.sizeOf(context).width,
              );
              return AppHomeNavigationScope(
                canShowHomeButton: (ctx) {
                  final router = GoRouter.maybeOf(ctx);
                  if (router == null) return true;
                  return !router.routerDelegate.currentConfiguration.matches
                      .any(
                        (m) => m.matchedLocation == Routes.macroTrackerLog.name,
                      );
                },
                child: AppSizesScope(
                  sizes: AppSizes.forScreenSize(screenSize),
                  appBarTokens: AppBarTokens.forScreenSize(screenSize),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
