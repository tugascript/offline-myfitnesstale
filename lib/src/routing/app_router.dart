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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/utils/enums.dart';
import '../ui/core/design_system/design_system.dart';
import '../ui/exercises/screens/equipment_details_screen.dart';
import '../ui/exercises/screens/equipments_list_screen.dart';
import '../ui/exercises/screens/exercise_detail_screen.dart';
import '../ui/exercises/screens/exercise_edit_screen.dart';
import '../ui/exercises/screens/exercise_goals_list_screen.dart';
import '../ui/exercises/screens/exercise_progress_screen.dart';
import '../ui/exercises/screens/exercise_records_list_screen.dart';
import '../ui/exercises/screens/exercises_list_screen.dart';
import '../ui/foods/screens/food_details_screen.dart';
import '../ui/foods/screens/food_edit_screen.dart';
import '../ui/foods/screens/foods_screen.dart';
import '../ui/home/screens/main_navigation_screen.dart';
import '../ui/home/screens/profile/create_profile_screen.dart';
import '../ui/home/screens/profile/onboarding_screen.dart';
import '../ui/macros/screens/log_nutrition_screen.dart';
import '../ui/macros/screens/macro_goal_edit_screen.dart';
import '../ui/macros/screens/macro_goals_screen.dart';
import '../ui/macros/screens/macro_tracker_screen.dart';
import '../ui/macros/utils/macro_goal_form_defaults.dart';
import '../ui/recipes/screens/recipe_details_screen.dart';
import '../ui/recipes/screens/recipe_edit_screen.dart';
import '../ui/recipes/screens/recipes_screen.dart';
import '../ui/weight/screens/weight_goals_screen.dart';
import '../ui/weight/screens/weight_records_screen.dart';
import '../ui/workout_plans/screens/active_workout_plan_screen.dart';
import '../ui/workout_plans/screens/workout_plan_detail_screen.dart';
import '../ui/workout_plans/screens/workout_plan_edit_screen.dart';
import '../ui/workout_plans/screens/workout_plan_history_screen.dart';
import '../ui/workout_plans/screens/workout_plans_list_screen.dart';
import '../ui/workouts/screens/active_workout_screen.dart';
import '../ui/workouts/screens/create_workout_record_screen.dart';
import '../ui/workouts/screens/update_workout_record_screen.dart';
import '../ui/workouts/screens/training_analytics_screen.dart';
import '../ui/workouts/screens/workout_detail_screen.dart';
import '../ui/workouts/screens/workout_edit_screen.dart';
import '../ui/workouts/screens/workout_targets_screen.dart';
import '../ui/workouts/screens/workout_history_detail_screen.dart';
import '../ui/workouts/screens/workout_history_screen.dart';
import '../ui/workouts/screens/workouts_list_screen.dart';
import 'routes.dart';

sealed class AppRouter {
  static final List<GoRoute> _routes = <GoRoute>[
    GoRoute(
      path: Routes.home.name,
      builder: (context, state) =>
          MainNavigationScreen(homeResetToken: state.extra),
    ),
    GoRoute(
      path: Routes.createProfile.name,
      builder: (context, state) => const CreateProfileScreen(),
    ),
    GoRoute(
      path: Routes.onboarding.name,
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: Routes.weightGoal.name,
      builder: (context, state) => const WeightGoalScreen(),
    ),
    GoRoute(
      path: Routes.weightRecords.name,
      builder: (context, state) => const WeightRecordsScreen(),
    ),
    GoRoute(
      path: Routes.equipments.name,
      builder: (context, state) => const EquipmentsListScreen(),
    ),
    GoRoute(
      path: Routes.equipmentDetails.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return EquipmentDetailsScreen(equipmentId: id);
      },
    ),
    GoRoute(
      path: Routes.exercises.name,
      builder: (context, state) => const ExercisesListScreen(),
    ),
    GoRoute(
      path: Routes.exerciseCreate.name,
      builder: (context, state) {
        final initialType = switch (state.uri.queryParameters['type']) {
          'cardio' => ExerciseType.cardio,
          _ => ExerciseType.strength,
        };
        final draftScope = state.uri.queryParameters['draftScope'];
        return ExerciseEditScreen.create(
          initialType: initialType,
          draftScope: draftScope,
        );
      },
    ),
    GoRoute(
      path: Routes.exerciseEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return ExerciseEditScreen.edit(exerciseId: id);
      },
    ),
    GoRoute(
      path: Routes.exerciseProgress.name,
      builder: (context, state) {
        final initialType = switch (state.uri.queryParameters['type']) {
          'cardio' => ExerciseType.cardio,
          _ => ExerciseType.strength,
        };
        return ExerciseProgressScreen(initialType: initialType);
      },
    ),
    GoRoute(
      path: Routes.exerciseDetail.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        final exerciseType = switch (state.uri.queryParameters['type']) {
          'strength' => ExerciseType.strength,
          'cardio' => ExerciseType.cardio,
          _ => null,
        };
        return ExerciseDetailScreen(exerciseId: id, exerciseType: exerciseType);
      },
    ),
    GoRoute(
      path: Routes.workouts.name,
      builder: (context, state) => const WorkoutsScreen(),
    ),
    GoRoute(
      path: Routes.workoutEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutEditScreen(workoutId: id);
      },
    ),
    GoRoute(
      path: Routes.workoutTargets.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutTargetsScreen(workoutId: id);
      },
    ),
    GoRoute(
      path: Routes.trainingAnalytics.name,
      builder: (context, state) => const TrainingAnalyticsScreen(),
    ),
    GoRoute(
      path: Routes.workoutHistory.name,
      builder: (context, state) {
        final idParam = state.uri.queryParameters['id'];
        int? workoutId;
        if (idParam != null) {
          workoutId = int.tryParse(idParam);
          if (workoutId == null) {
            return const AppNotFoundScreen();
          }
        }

        final versionParam = state.uri.queryParameters['version'];
        int? version;
        if (versionParam != null) {
          if (workoutId == null) {
            return const AppNotFoundScreen();
          }
          version = int.tryParse(versionParam);
          if (version == null) {
            return const AppNotFoundScreen();
          }
        }

        return WorkoutHistoryScreen(workoutId: workoutId, version: version);
      },
    ),
    GoRoute(
      path: Routes.createWorkoutRecord.name,
      builder: (context, state) {
        final workoutId = int.tryParse(state.pathParameters['id'] ?? '');
        if (workoutId == null) {
          return const AppNotFoundScreen();
        }

        final version = int.tryParse(state.pathParameters['version'] ?? '');
        if (version == null) {
          return const AppNotFoundScreen();
        }

        return CreateWorkoutRecordScreen(
          workoutId: workoutId,
          version: version,
          workoutPlanRecordId: int.tryParse(
            state.uri.queryParameters['workoutPlanRecordId'] ?? '',
          ),
          week: int.tryParse(state.uri.queryParameters['week'] ?? ''),
          day: int.tryParse(state.uri.queryParameters['day'] ?? ''),
          workoutPosition: int.tryParse(
            state.uri.queryParameters['workoutPosition'] ?? '',
          ),
        );
      },
    ),
    GoRoute(
      path: Routes.workoutHistoryDetail.name,
      builder: (context, state) {
        final workoutId = int.tryParse(state.pathParameters['workoutId'] ?? '');
        if (workoutId == null) {
          return const AppNotFoundScreen();
        }

        final version = int.tryParse(state.pathParameters['version'] ?? '');
        if (version == null) {
          return const AppNotFoundScreen();
        }

        final workoutRecordId = int.tryParse(
          state.pathParameters['workoutRecordId'] ?? '',
        );
        if (workoutRecordId == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutHistoryDetailScreen(
          workoutId: workoutId,
          workoutRecordId: workoutRecordId,
          version: version,
        );
      },
    ),
    GoRoute(
      path: Routes.updateWorkoutRecord.name,
      builder: (context, state) {
        final workoutId = int.tryParse(state.pathParameters['workoutId'] ?? '');
        if (workoutId == null) {
          return const AppNotFoundScreen();
        }

        final version = int.tryParse(state.pathParameters['version'] ?? '');
        if (version == null) {
          return const AppNotFoundScreen();
        }

        final workoutRecordId = int.tryParse(
          state.pathParameters['workoutRecordId'] ?? '',
        );
        if (workoutRecordId == null) {
          return const AppNotFoundScreen();
        }

        return UpdateWorkoutRecordScreen(
          workoutId: workoutId,
          workoutRecordId: workoutRecordId,
          version: version,
        );
      },
    ),
    GoRoute(
      path: Routes.activeWorkout.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        final workoutPlanRecordId = int.tryParse(
          state.uri.queryParameters['workoutPlanRecordId'] ?? '',
        );
        final week = int.tryParse(state.uri.queryParameters['week'] ?? '');
        final day = int.tryParse(state.uri.queryParameters['day'] ?? '');
        final workoutPosition = int.tryParse(
          state.uri.queryParameters['workoutPosition'] ?? '',
        );
        return ActiveWorkoutScreen(
          workoutId: id,
          workoutPlanRecordId: workoutPlanRecordId,
          week: week,
          day: day,
          workoutPosition: workoutPosition,
        );
      },
    ),
    GoRoute(
      path: Routes.workoutDetail.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutDetailScreen(workoutId: id);
      },
    ),
    GoRoute(
      path: Routes.exerciseRecords.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return ExerciseRecordsListScreen(exerciseId: id);
      },
    ),
    GoRoute(
      path: Routes.workoutPlanList.name,
      builder: (context, state) => const WorkoutPlanListScreen(),
    ),
    GoRoute(
      path: Routes.workoutPlanHistory.name,
      builder: (context, state) {
        final idParam = state.uri.queryParameters['id'];
        int? id;
        if (idParam != null) {
          id = int.tryParse(idParam);
          if (id == null) {
            return const AppNotFoundScreen();
          }
        }

        final versionParam = state.uri.queryParameters['version'];
        int? version;
        if (versionParam != null) {
          if (id == null) {
            return const AppNotFoundScreen();
          }
          version = int.tryParse(versionParam);
          if (version == null) {
            return const AppNotFoundScreen();
          }
        }

        return WorkoutPlanHistoryScreen(workoutPlanId: id, version: version);
      },
    ),
    GoRoute(
      path: Routes.workoutPlanEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutPlanEditScreen(workoutPlanId: id);
      },
    ),
    GoRoute(
      path: Routes.activeWorkoutPlan.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return ActiveWorkoutPlanScreen(
          workoutPlanId: id,
          preserveBonusExecution:
              state.uri.queryParameters['preserveBonus'] == 'true',
        );
      },
    ),
    GoRoute(
      path: Routes.workoutPlanDetail.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return WorkoutPlanDetailScreen(workoutPlanId: id);
      },
    ),
    // Exercise Goals (Strength & Cardio)
    GoRoute(
      path: Routes.exerciseGoals.name,
      builder: (context, state) {
        final initialType = switch (state.uri.queryParameters['type']) {
          'cardio' => ExerciseType.cardio,
          _ => ExerciseType.strength,
        };
        return ExerciseGoalsListScreen(initialType: initialType);
      },
    ),
    // Foods (static before dynamic)
    GoRoute(
      path: Routes.foods.name,
      builder: (context, state) => const FoodsScreen(),
    ),
    GoRoute(
      path: Routes.foodCreate.name,
      builder: (context, state) => FoodEditScreen.create(
        draftScope: state.uri.queryParameters['draftScope'],
      ),
    ),
    GoRoute(
      path: Routes.foodEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return FoodEditScreen.edit(foodId: id);
      },
    ),
    GoRoute(
      path: Routes.foodDetails.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return FoodDetailsScreen(foodId: id);
      },
    ),
    // Recipes (static before dynamic)
    GoRoute(
      path: Routes.recipes.name,
      builder: (context, state) => const RecipesScreen(),
    ),
    GoRoute(
      path: Routes.recipeCreate.name,
      builder: (context, state) => RecipeEditScreen.create(
        draftScope: state.uri.queryParameters['draftScope'],
      ),
    ),
    GoRoute(
      path: Routes.recipeEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return RecipeEditScreen.edit(recipeId: id);
      },
    ),
    GoRoute(
      path: Routes.recipeDetails.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return RecipeDetailsScreen(recipeId: id);
      },
    ),
    // Macro Goals & Tracker (static before dynamic)
    GoRoute(
      path: Routes.macroGoals.name,
      builder: (context, state) => const MacroGoalsScreen(),
    ),
    GoRoute(
      path: Routes.macroGoalCreate.name,
      builder: (context, state) {
        final useRecommended =
            state.uri.queryParameters['recommended'] == 'true';
        return MacroGoalEditScreen.create(
          draftScope: state.uri.queryParameters['draftScope'],
          defaults: useRecommended
              ? MacroGoalFormDefaults.recommended2000Kcal
              : null,
        );
      },
    ),
    GoRoute(
      path: Routes.macroGoalEdit.name,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '');
        if (id == null) {
          return const AppNotFoundScreen();
        }
        return MacroGoalEditScreen.edit(goalId: id);
      },
    ),
    GoRoute(
      path: Routes.macroTracker.name,
      builder: (context, state) => const MacroTrackerScreen(),
    ),
    GoRoute(
      path: Routes.macroTrackerLog.name,
      builder: (context, state) {
        final dateParam = state.uri.queryParameters['date'];
        final selectedDate =
            (dateParam != null
                ? DateTime.tryParse(dateParam)?.toLocal()
                : null) ??
            DateTime.now();
        final hour = int.tryParse(state.uri.queryParameters['hour'] ?? '');
        final minute =
            int.tryParse(state.uri.queryParameters['minute'] ?? '') ?? 0;
        final initialTime =
            (hour != null &&
                hour >= 0 &&
                hour <= 23 &&
                minute >= 0 &&
                minute <= 59)
            ? TimeOfDay(hour: hour, minute: minute)
            : null;
        final mealTypeParam = state.uri.queryParameters['mealType'];
        final initialMealType = mealTypeParam != null
            ? MealType.values
                      .where((m) => m.name == mealTypeParam)
                      .firstOrNull ??
                  MealType.snack
            : MealType.snack;
        return LogNutritionScreen(
          selectedDate: selectedDate,
          initialTime: initialTime,
          initialMealType: initialMealType,
        );
      },
    ),
  ];

  static GoRouter createRouter({String? initialLocation}) {
    return GoRouter(
      routes: _routes,
      initialLocation: initialLocation ?? Routes.home.name,
      errorBuilder: (context, state) => const AppNotFoundScreen(),
    );
  }

  static final GoRouter _router = createRouter();

  static GoRouter get router => _router;
}
