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

enum Routes {
  home('/'),
  createProfile('/setup/create-profile'),
  onboarding('/onboarding'),
  weightGoal('/weight-goal'),
  weightRecords('/weight-records'),
  equipments('/equipments'),
  equipmentDetails('/equipments/:id'),
  exercises('/exercises'),
  exerciseCreate('/exercises/create'),
  exerciseEdit('/exercises/:id/edit'),
  exerciseProgress('/exercises/progress'),
  exerciseDetail('/exercises/:id'),
  workouts('/workouts'),
  workoutEdit('/workouts/:id/edit'),
  workoutTargets('/workouts/:id/targets'),
  trainingAnalytics('/workouts/analytics'),
  workoutHistory('/workouts/history'),
  createWorkoutRecord('/workouts/:id/history/:version/records/create'),
  workoutHistoryDetail(
    '/workouts/:workoutId/history/:version/records/:workoutRecordId',
  ),
  updateWorkoutRecord(
    '/workouts/:workoutId/history/:version/records/:workoutRecordId/update',
  ),
  activeWorkout('/workouts/:id/active'),
  workoutDetail('/workouts/:id'),
  exerciseRecords('/exercises/:id/records'),
  workoutPlanList('/workout-plans'),
  workoutPlanHistory('/workout-plans/history'),
  workoutPlanEdit('/workout-plans/:id/edit'),
  activeWorkoutPlan('/workout-plans/:id/active'),
  workoutPlanDetail('/workout-plans/:id'),
  exerciseGoals('/exercise-goals'),
  foods('/foods'),
  foodCreate('/foods/create'),
  foodEdit('/foods/:id/edit'),
  foodDetails('/foods/:id'),
  recipes('/recipes'),
  recipeCreate('/recipes/create'),
  recipeEdit('/recipes/:id/edit'),
  recipeDetails('/recipes/:id'),
  macroGoals('/macro-goals'),
  macroGoalCreate('/macro-goals/create'),
  macroGoalEdit('/macro-goals/:id/edit'),
  macroTracker('/macro-tracker'),
  macroTrackerLog('/macro-tracker/log');

  final String name;

  const Routes(this.name);
}
