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
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/equipments/equipment_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/exercise_card.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/workout_plan_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/workout_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const strengthExercise = ExerciseDto(
    id: 1,
    name: 'Barbell Bench Press',
    description: 'Chest press',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
    difficulty: Difficulty.intermediate,
  );
  const cardioExercise = ExerciseDto(
    id: 2,
    name: 'Rowing Machine',
    description: 'Cardio row',
    details: CardioExerciseDetails(
      defaultMode: CardioBaseMode.units,
      unitType: CardioUnitType.distance,
      unit: 'm',
    ),
    createdBy: CreatedBy.system,
    difficulty: Difficulty.beginner,
  );
  const strengthWorkout = WorkoutDto(
    id: 1,
    name: 'Upper Body Strength',
    muscleGroups: {MuscleGroup.push, MuscleGroup.pull},
    muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
    difficulty: Difficulty.intermediate,
    version: 1,
    isFavorite: false,
    totalSets: 12,
    totalReps: 96,
    editorType: EditorType.basic,
    createdBy: CreatedBy.system,
  );
  const cardioWorkout = WorkoutDto(
    id: 2,
    name: 'Rowing 500m Sprint Intervals',
    muscleGroups: {},
    muscles: TargetMuscles(primary: {}, secondary: {}),
    difficulty: Difficulty.advanced,
    version: 1,
    isFavorite: false,
    totalSets: 6,
    totalReps: 6,
    editorType: EditorType.cardio,
    createdBy: CreatedBy.system,
  );
  const equipment = EquipmentDto(
    id: 1,
    name: 'Dumbbells',
    createdBy: CreatedBy.system,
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
    createdBy: CreatedBy.system,
    currentVersion: 1,
  );
  const food = FoodDto(
    id: 1,
    name: 'Chicken Breast',
    category: FoodCategory.meatAndPoultry,
    caloriesBase: 165,
    proteinBase: 31,
    carbsBase: 0,
    fatBase: 4,
    servingSizeBaseGrams: 100,
    isFavorite: false,
    createdBy: CreatedBy.system,
    portions: [],
  );
  const recipe = RecipeDto(
    id: 1,
    name: 'Protein Oats',
    servingsYield: 1,
    servingCalories: 420,
    servingProtein: 35,
    servingCarbs: 50,
    servingFat: 8,
    isFavorite: false,
    createdBy: CreatedBy.system,
    items: [],
  );

  for (final (name, theme) in [
    ('light', ThemeGenerator.lightTheme),
    ('dark', ThemeGenerator.darkTheme),
  ]) {
    testWidgets(
      'all 6 library cards render fallback visuals cleanly at real 320px/200% ($name)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ExerciseCard(exercise: strengthExercise, onTap: () {}),
                    ExerciseCard(exercise: cardioExercise, onTap: () {}),
                    WorkoutCard(workout: strengthWorkout, onTap: () {}),
                    WorkoutCard(workout: cardioWorkout, onTap: () {}),
                    EquipmentCard(equipment: equipment, onTap: () {}),
                    WorkoutPlanCard(plan: plan, onTap: () {}),
                    FoodListItemWidget(food: food, onTap: () {}),
                    RecipeListItemWidget(recipe: recipe, onTap: () {}),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppThumbnailFrame), findsNWidgets(8));
        expect(find.byType(MiniMusclesThumbnail), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'missing local photo falls back to SVG inside a single AppThumbnailFrame',
    (tester) async {
      const missingAsset = EquipmentDto(
        id: 99,
        name: 'Kettlebell',
        picture: PictureDto(
          storage: PictureStorage.assets,
          uri: 'assets/does_not_exist_12345.png',
        ),
        createdBy: CreatedBy.user,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.darkTheme,
          home: Scaffold(
            body: EquipmentCard(equipment: missingAsset, onTap: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EntityThumbnail), findsOneWidget);
      expect(find.byType(AppThumbnailFrame), findsOneWidget);
      expect(find.byType(AppIllustration), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('FoodCategoryThumbnail covers all 14 FoodCategory values', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeGenerator.lightTheme,
        home: Scaffold(
          body: Wrap(
            children: [
              for (final category in FoodCategory.values)
                FoodCategoryThumbnail(category: category),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byType(FoodCategoryThumbnail),
      findsNWidgets(FoodCategory.values.length),
    );
    expect(tester.takeException(), isNull);
  });
}
