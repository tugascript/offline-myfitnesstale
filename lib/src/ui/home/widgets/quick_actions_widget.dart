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

import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import './quick_action_category.dart';
import './quick_action_category_card.dart';
import './quick_action_destination_sheet.dart';

class QuickActionsWidget extends StatelessWidget {
  const QuickActionsWidget({super.key});

  static final categories = [
    QuickActionCategory(
      id: 'training',
      title: 'Workout Plans',
      subtitle: 'Train and organise your workouts',
      icon: Icons.fitness_center,
      svgAssetPath: 'assets/svgs/categories/workout_plans.svg',
      destinations: [
        QuickActionDestination(
          'workouts',
          'Workouts',
          Icons.fitness_center,
          Routes.workouts.name,
        ),
        QuickActionDestination(
          'workout-history',
          'Workout History',
          Icons.history,
          Routes.workoutHistory.name,
        ),
        QuickActionDestination(
          'workout-plans',
          'Workout Plans',
          Icons.event_note,
          Routes.workoutPlanList.name,
        ),
        QuickActionDestination(
          'workout-plan-history',
          'Workout Plan History',
          Icons.event_note_outlined,
          Routes.workoutPlanHistory.name,
        ),
        QuickActionDestination(
          'training-analytics',
          'Training Analytics',
          Icons.analytics_outlined,
          Routes.trainingAnalytics.name,
        ),
      ],
    ),
    QuickActionCategory(
      id: 'weight',
      title: 'Weight Goals',
      subtitle: 'Track your weight and targets',
      icon: Icons.monitor_weight_outlined,
      svgAssetPath: 'assets/svgs/categories/weight_goals.svg',
      destinations: [
        QuickActionDestination(
          'weight-records',
          'Weight Records',
          Icons.monitor_weight_outlined,
          Routes.weightRecords.name,
        ),
        QuickActionDestination(
          'weight-goal',
          'Weight Goals',
          Icons.flag_outlined,
          Routes.weightGoal.name,
        ),
      ],
    ),
    QuickActionCategory(
      id: 'exercises',
      title: 'Exercises',
      subtitle: 'Explore exercises and track progress',
      icon: Icons.sports_gymnastics,
      svgAssetPath: 'assets/svgs/categories/exercises.svg',
      destinations: [
        QuickActionDestination(
          'exercises',
          'Exercises',
          Icons.sports_gymnastics,
          Routes.exercises.name,
        ),
        QuickActionDestination(
          'exercise-progress',
          'Exercise Progress',
          Icons.trending_up,
          Routes.exerciseProgress.name,
        ),
        QuickActionDestination(
          'exercise-goals',
          'Strength & Cardio Goals',
          Icons.emoji_events_outlined,
          Routes.exerciseGoals.name,
        ),
        QuickActionDestination(
          'equipments',
          'Equipment',
          Icons.build_outlined,
          Routes.equipments.name,
        ),
      ],
    ),
    QuickActionCategory(
      id: 'nutrition',
      title: 'Nutrition',
      subtitle: 'Track macros and manage your food',
      icon: Icons.restaurant_menu,
      svgAssetPath: 'assets/svgs/categories/nutrition.svg',
      destinations: [
        QuickActionDestination(
          'macro-goals',
          'Macro Goals',
          Icons.pie_chart_outline,
          Routes.macroGoals.name,
        ),
        QuickActionDestination(
          'recipe',
          'Recipes',
          Icons.menu_book,
          Routes.recipes.name,
        ),
        QuickActionDestination(
          'food',
          'Foods',
          Icons.lunch_dining_outlined,
          Routes.foods.name,
        ),
      ],
    ),
  ];

  Future<void> _openCategory(
    BuildContext context,
    QuickActionCategory category,
  ) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    // design-system-allow: awaits sheet route completion before navigation
    final sheet = ModalBottomSheetRoute<String>(
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const BeveledRectangleBorder(),
      builder: (context) => QuickActionDestinationSheet(category: category),
    );
    final route = await navigator.push(sheet);
    await sheet.completed;
    if (route != null && context.mounted) {
      // The sheet is fully dismissed, so Back returns straight to Home.
      await context.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppSection(
      title: 'Quick Actions',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final minimumWidth = MediaQuery.textScalerOf(context)
              .scale(sizes.formFieldMinWidth);
          final columns =
              constraints.maxWidth >= minimumWidth * 2 + sizes.spacing ? 2 : 1;
          return Column(
            children: [
              for (
                var start = 0;
                start < categories.length;
                start += columns
              ) ...[
                if (start > 0) SizedBox(height: sizes.halfSpacing),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (
                      var index = start;
                      index < start + columns;
                      index++
                    ) ...[
                      if (index > start) SizedBox(width: sizes.halfSpacing),
                      Expanded(
                        child: QuickActionCategoryCard(
                          key: ValueKey(
                            'quick-action-category-${categories[index].id}',
                          ),
                          category: categories[index],
                          onTap: () =>
                              _openCategory(context, categories[index]),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
