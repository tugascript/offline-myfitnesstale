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
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/home/widgets/active/empty_active_plan.dart';
import 'package:myfitnesstale/src/ui/home/widgets/active/empty_macro_goal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/profile_header.dart';
import 'package:myfitnesstale/src/ui/home/widgets/quick_actions_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_plan_progress_summary.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const food = FoodDto(
    id: 1,
    name: 'Greek Yogurt Plain High Protein',
    category: FoodCategory.dairyAndEggs,
    caloriesBase: 100,
    proteinBase: 17,
    carbsBase: 6,
    fatBase: 0,
    servingSizeBaseGrams: 170,
    brand: 'Farm Co',
    isFavorite: false,
    createdBy: CreatedBy.user,
    portions: [],
  );
  const recipe = RecipeDto(
    id: 1,
    name: 'High Protein Chicken Rice Bowl',
    description: null,
    servingsYield: 2,
    servingCalories: 520,
    servingProtein: 45,
    servingCarbs: 55,
    servingFat: 12,
    isFavorite: false,
    createdBy: CreatedBy.user,
    items: [],
  );
  const plan = WorkoutPlanDto(
    id: 1,
    name: '4-Day Upper Lower Split',
    difficulty: Difficulty.intermediate,
    scheduleType: WorkoutPlanScheduleType.fixed,
    totalWeeks: 8,
    totalDays: 32,
    totalWorkouts: 32,
    isFavorite: false,
    createdBy: CreatedBy.user,
    currentVersion: 1,
  );
  final profile = ProfileDto(
    id: 1,
    name: '🏋️‍♂️ Alex Rivera',
    height: 183,
    gender: Gender.other,
    birthdate: DateTime(1995, 1, 1),
  );
  const system = SystemDto(
    id: 1,
    units: Units.imperial,
    theme: ThemeType.system,
    initialSetup: SetUpStatus.completed,
    notificationsOn: false,
  );

  for (final (name, theme) in [
    ('light', ThemeGenerator.lightTheme),
    ('dark', ThemeGenerator.darkTheme),
  ]) {
    testWidgets('bottom-nav & library visuals smoke ($name, 320px/200% text)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              disableAnimations: false,
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    const QuickActionsWidget(),
                    const EmptyActivePlan(),
                    const EmptyMacroGoal(),
                    ProfileHeader(
                      profile: profile,
                      system: system,
                      isEditing: false,
                      editOnPress: () {},
                    ),
                    FoodListItemWidget(food: food, onTap: () {}),
                    RecipeListItemWidget(recipe: recipe, onTap: () {}),
                    WorkoutPlanCard(plan: plan, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppIllustration), findsNWidgets(6));
      expect(find.byIcon(Icons.snooze), findsNothing);
      expect(find.byType(CircleAvatar), findsNothing);
      expect(find.text('🏋️‍♂️R'), findsOneWidget);
      expect(find.byType(MacroRatioStrip), findsNWidgets(2));
      // Static list cards must not mount TweenAnimationBuilder.
      expect(
        find.byWidgetPredicate((w) => w is TweenAnimationBuilder),
        findsNothing,
      );
      for (final emoji in const ['📅', '☀️', '🏋️']) {
        expect(find.text(emoji), findsNothing);
      }

      // Verify ActivePlanProgressSummary uses AppSegmentedGauge safely.
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              disableAnimations: true,
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: ActivePlanProgressSummary(
                  planName: 'Very Long Upper Lower Strength Block',
                  completedWorkouts: 120,
                  totalWorkouts: 240,
                  progressPercentage: 50,
                  completedWeeks: 12,
                  totalWeeks: 24,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppSegmentedGauge), findsOneWidget);
      expect(find.byType(AppLinearProgressBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
