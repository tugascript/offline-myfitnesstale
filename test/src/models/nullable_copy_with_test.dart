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

import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_details_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_details_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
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
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/cardio_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/equipment_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/strength_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_goal_dto.dart';
import 'package:myfitnesstale/src/data/repositories/weight/dtos/weight_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';

void main() {
  group('nullable copyWith fields', () {
    test('Micronutrients can preserve, clear, and replace nullable values', () {
      const micronutrients = Micronutrients(potassiumMg: 250, zincMg: 3);

      expect(micronutrients.copyWith().potassiumMg, 250);
      expect(
        micronutrients.copyWith(potassiumMg: const Nullable(null)).potassiumMg,
        isNull,
      );
      expect(micronutrients.copyWith(zincMg: const Nullable(5)).zincMg, 5);
    });

    test('Food can preserve, clear, and replace nullable text fields', () {
      final food = Food.create(
        name: 'Oats',
        category: FoodCategory.grainsAndCereals,
        brand: 'Mill',
        servingSizeBaseGrams: 100,
        caloriesBase: 380,
        proteinBase: 13,
        carbsBase: 68,
        fatBase: 7,
      );

      expect(food.copyWith().brand, 'Mill');
      expect(food.copyWith(brand: const Nullable(null)).brand, isNull);
      expect(food.copyWith(brand: const Nullable('Farm')).brand, 'Farm');
      expect(food.copyWith(id: const Nullable(12)).id, 12);
      expect(food.copyWith(id: const Nullable(null)).id, isNull);
    });

    test('StrengthGoal and StrengthGoalDto can clear nullable fields', () {
      final completedAt = DateTime(2026, 10, 12);
      final model = StrengthGoal.create(
        name: 'Bench press',
        targetReps: 5,
        targetWeight: 80000,
        targetMaxStrength: 90000,
        exerciseId: 2,
        startDate: 1700000000,
      );

      expect(model.copyWith().name, 'Bench press');
      expect(model.copyWith(name: const Nullable(null)).name, isNull);
      expect(model.copyWith(name: const Nullable('Squat')).name, 'Squat');

      final goal = StrengthGoalDto(
        id: 1,
        name: 'Bench press',
        targetReps: 5,
        targetWeight: 80000,
        targetMaxStrength: 90000,
        exerciseId: 2,
        status: ProgressStatus.completed,
        startDate: DateTime(2026, 10, 1),
        completedAt: completedAt,
      );

      expect(goal.copyWith().name, 'Bench press');
      expect(goal.copyWith(name: const Nullable(null)).name, isNull);
      expect(goal.copyWith(name: const Nullable('Deadlift')).name, 'Deadlift');
      expect(goal.copyWith().completedAt, completedAt);
      expect(
        goal.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
      expect(
        goal
            .copyWith(completedAt: Nullable(DateTime(2026, 10, 11)))
            .completedAt,
        DateTime(2026, 10, 11),
      );

      final exerciseDto = ExerciseDto(
        id: 2,
        name: 'Bench Press',
        description: '',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        createdBy: CreatedBy.system,
      );
      expect(
        exerciseDto.getDetails<StrengthExerciseDetails>()?.muscleGroup,
        MuscleGroup.push,
      );
      expect(exerciseDto.getDetails<CardioExerciseDetails>(), isNull);
      expect(goal.copyWith().exercise, isNull);
      expect(
        goal.copyWith(exercise: Nullable(exerciseDto)).exercise,
        exerciseDto,
      );
      expect(
        goal
            .copyWith(exercise: Nullable(exerciseDto))
            .copyWith(exercise: const Nullable(null))
            .exercise,
        isNull,
      );
    });

    test('CardioGoal and CardioGoalDto can preserve, clear, and replace nullable fields', () {
      final completedAt = DateTime(2026, 10, 12);
      final model = CardioGoal.create(
        name: 'Sub-25 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: 4,
        startDate: 1700000000,
        status: ProgressStatus.completed,
        completedAt: 1700086400,
      ).copyWith(id: const Nullable(1));

      expect(model.copyWith().id, 1);
      expect(model.copyWith(id: const Nullable(null)).id, isNull);
      expect(model.copyWith().name, 'Sub-25 5K');
      expect(model.copyWith(name: const Nullable(null)).name, isNull);
      expect(model.copyWith(name: const Nullable('10K Run')).name, '10K Run');
      expect(model.copyWith().completedAt, 1700086400);
      expect(
        model.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
      expect(
        model.copyWith(completedAt: const Nullable(1700172800)).completedAt,
        1700172800,
      );
      expect(
        model.copyWith(mode: CardioBaseMode.time).mode,
        CardioBaseMode.time,
      );
      expect(model.copyWith(targetQuantity: 10).targetQuantity, 10);
      expect(model.copyWith(targetDurationSecs: 3000).targetDurationSecs, 3000);

      final dto = CardioGoalDto(
        id: 1,
        name: 'Sub-25 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: 4,
        status: ProgressStatus.completed,
        startDate: DateTime(2026, 10, 1),
        completedAt: completedAt,
      );

      expect(dto.copyWith().name, 'Sub-25 5K');
      expect(dto.copyWith(name: const Nullable(null)).name, isNull);
      expect(dto.copyWith(name: const Nullable('10K Run')).name, '10K Run');
      expect(dto.copyWith().completedAt, completedAt);
      expect(
        dto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
      expect(
        dto.copyWith(completedAt: Nullable(DateTime(2026, 10, 11))).completedAt,
        DateTime(2026, 10, 11),
      );

      final exerciseDto = ExerciseDto(
        id: 4,
        name: 'Running',
        description: '',
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        createdBy: CreatedBy.system,
      );
      expect(dto.copyWith().exercise, isNull);
      expect(
        dto.copyWith(exercise: Nullable(exerciseDto)).exercise,
        exerciseDto,
      );
      expect(
        dto
            .copyWith(exercise: Nullable(exerciseDto))
            .copyWith(exercise: const Nullable(null))
            .exercise,
        isNull,
      );
    });

    test('WeightRecord and WeightRecordDto can clear nullable fields', () {
      final record = WeightRecord.create(
        weight: 80000,
        recordDate: 1700000000,
        fatPercentage: 1800,
        pictureUri: 'file:///photo.jpg',
        weightGoalId: 3,
      );

      expect(record.copyWith().fatPercentage, 1800);
      expect(record.copyWith().pictureUri, 'file:///photo.jpg');
      expect(record.copyWith().weightGoalId, 3);
      expect(
        record.copyWith(fatPercentage: const Nullable(null)).fatPercentage,
        isNull,
      );
      expect(
        record.copyWith(pictureUri: const Nullable(null)).pictureUri,
        isNull,
      );
      expect(
        record.copyWith(weightGoalId: const Nullable(null)).weightGoalId,
        isNull,
      );

      final dto = WeightRecordDto.fromModel(
        record.copyWith(id: const Nullable(1)),
      );
      expect(dto.copyWith().fatPercentage, 1800);
      expect(
        dto.copyWith(fatPercentage: const Nullable(null)).fatPercentage,
        isNull,
      );
      expect(dto.copyWith(pictureUri: const Nullable(null)).pictureUri, isNull);
    });

    test('WeightGoal and WeightGoalDto can clear nullable fields', () {
      final goal = WeightGoal.create(
        targetWeight: 75000,
        targetFatPercentage: 1500,
        startDate: 1700000000,
        phase: WeightGoalPhase.cut,
        status: ProgressStatus.completed,
        completedAt: 1700086400,
      );

      expect(goal.copyWith().targetFatPercentage, 1500);
      expect(goal.copyWith().completedAt, 1700086400);
      expect(
        goal
            .copyWith(targetFatPercentage: const Nullable(null))
            .targetFatPercentage,
        isNull,
      );
      expect(
        goal.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final dto = WeightGoalDto.fromModel(goal.copyWith(id: const Nullable(1)));
      expect(dto.copyWith().targetFatPercentage, 1500);
      expect(
        dto
            .copyWith(targetFatPercentage: const Nullable(null))
            .targetFatPercentage,
        isNull,
      );
      expect(
        dto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
    });

    test('Equipment, Exercise, ExerciseRecord and their DTOs can clear nullable fields', () {
      const pic = PictureData(
        uri: 'file:///pic.jpg',
        storage: PictureStorage.files,
      );
      const vid = VideoData(
        uri: 'https://youtu.be/1',
        platform: VideoPlatform.youtube,
      );

      final equipment = Equipment.create(
        name: 'Barbell',
        picture: pic,
        isFavorite: true,
      ).copyWith(id: const Nullable(1));
      expect(equipment.copyWith().picture, pic);
      expect(equipment.copyWith(picture: const Nullable(null)).picture, isNull);
      final equipmentDto = EquipmentDto.fromModel(equipment);
      expect(equipmentDto.copyWith().picture, isNotNull);
      expect(
        equipmentDto.copyWith(picture: const Nullable(null)).picture,
        isNull,
      );

      const strengthDetails = StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
      );
      final exercise = Exercise.create(
        name: 'Bench Press',
        type: ExerciseType.strength,
        description: 'Flat bench',
        picture: pic,
        video: vid,
        difficulty: Difficulty.intermediate,
      ).copyWith(id: const Nullable(2));
      expect(exercise.copyWith().description, 'Flat bench');
      expect(
        exercise.copyWith(description: const Nullable(null)).description,
        isNull,
      );
      expect(exercise.copyWith(picture: const Nullable(null)).picture, isNull);
      expect(exercise.copyWith(video: const Nullable(null)).video, isNull);
      expect(
        exercise.copyWith(difficulty: const Nullable(null)).difficulty,
        isNull,
      );
      final cardioExercise = exercise.copyWith(type: ExerciseType.cardio);
      expect(cardioExercise.type, ExerciseType.cardio);

      final strengthRow = StrengthExercise.fromDetails(
        exerciseId: 2,
        details: strengthDetails,
      ).copyWith(id: const Nullable(10));
      expect(strengthRow, isA<ExerciseDetailsModel<StrengthExerciseDetails>>());
      expect(StrengthExercise.fromMap(strengthRow.toMap()), strengthRow);
      expect(strengthRow.toDetails(), strengthDetails);
      expect(strengthRow.copyWith(id: const Nullable(null)).id, isNull);
      expect(
        strengthRow
            .copyWith(
              muscleGroup: MuscleGroup.pull,
              weightProgress: ExerciseWeightProgress.negative,
            )
            .toDetails(),
        const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.pull,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.negative,
        ),
      );

      const cardioDetails = CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      );
      final cardioRow = CardioExercise.fromDetails(
        exerciseId: 2,
        details: cardioDetails,
      ).copyWith(id: const Nullable(11));
      expect(cardioRow, isA<ExerciseDetailsModel<CardioExerciseDetails>>());
      expect(CardioExercise.fromMap(cardioRow.toMap()), cardioRow);
      expect(cardioRow.toDetails(), cardioDetails);
      final List<ExerciseDetailsModel<ExerciseDetails>> detailModels = [
        strengthRow,
        cardioRow,
      ];
      expect(detailModels.map((model) => model.toDetails()).toList(), [
        strengthDetails,
        cardioDetails,
      ]);
      expect(cardioRow.copyWith(id: const Nullable(null)).id, isNull);
      expect(
        cardioRow
            .copyWith(
              defaultMode: CardioBaseMode.units,
              unitType: CardioUnitType.action,
              unit: 'jumps',
            )
            .toDetails(),
        const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.action,
          unit: 'jumps',
        ),
      );

      final exerciseDto = ExerciseDto.fromModel(
        exercise,
        details: strengthDetails,
        equipments: [equipmentDto],
      );
      expect(exerciseDto.copyWith().difficulty, Difficulty.intermediate);
      expect(
        exerciseDto.copyWith(difficulty: const Nullable(null)).difficulty,
        isNull,
      );
      expect(
        exerciseDto.copyWith(equipments: const Nullable(null)).equipments,
        isNull,
      );

      final record = ExerciseRecord.create(
        exerciseId: 2,
        type: ExerciseType.strength,
        recordDate: 1700000000,
        picture: pic,
        video: vid,
      ).copyWith(id: const Nullable(3));
      expect(record.copyWith().picture, pic);
      expect(record.copyWith(picture: const Nullable(null)).picture, isNull);
      expect(record.copyWith(video: const Nullable(null)).video, isNull);
      expect(
        record.copyWith(type: ExerciseType.cardio).type,
        ExerciseType.cardio,
      );

      final strengthRecordDetails = StrengthExerciseRecordDetails.create(
        weight: 80000,
        reps: 5,
      );
      final strengthRecordRow = StrengthExerciseRecord.fromDetails(
        exerciseRecordId: 3,
        details: strengthRecordDetails,
      ).copyWith(id: const Nullable(20));
      expect(
        strengthRecordRow,
        isA<ExerciseRecordDetailsModel<StrengthExerciseRecordDetails>>(),
      );
      expect(
        StrengthExerciseRecord.fromMap(strengthRecordRow.toMap()),
        strengthRecordRow,
      );
      expect(strengthRecordRow.toDetails(), strengthRecordDetails);
      expect(strengthRecordRow.copyWith(id: const Nullable(null)).id, isNull);

      const cardioRecordDetails = CardioExerciseRecordDetails(
        mode: CardioBaseMode.units,
        quantity: 5,
        durationSecs: 1500,
      );
      final cardioRecordRow = CardioExerciseRecord.fromDetails(
        exerciseRecordId: 4,
        details: cardioRecordDetails,
      ).copyWith(id: const Nullable(21));
      expect(
        cardioRecordRow,
        isA<ExerciseRecordDetailsModel<CardioExerciseRecordDetails>>(),
      );
      expect(
        CardioExerciseRecord.fromMap(cardioRecordRow.toMap()),
        cardioRecordRow,
      );
      expect(cardioRecordRow.toDetails(), cardioRecordDetails);
      expect(cardioRecordRow.copyWith(id: const Nullable(null)).id, isNull);

      final recordDto = ExerciseRecordDto.fromModel(
        record,
        details: strengthRecordDetails,
        exercise: exerciseDto,
      );
      expect(recordDto.type, ExerciseType.strength);
      expect(
        recordDto.getDetails<StrengthExerciseRecordDetails>(),
        strengthRecordDetails,
      );
      expect(recordDto.getDetails<CardioExerciseRecordDetails>(), isNull);
      expect(recordDto.copyWith().exercise, exerciseDto);
      expect(
        recordDto.copyWith(exercise: const Nullable(null)).exercise,
        isNull,
      );
      expect(recordDto.copyWith(picture: const Nullable(null)).picture, isNull);
      expect(
        recordDto.copyWith(details: cardioRecordDetails).type,
        ExerciseType.cardio,
      );

      const pagination = ExerciseRecordPagination(
        exerciseId: 2,
        exerciseType: ExerciseType.cardio,
        limit: 20,
        offset: 0,
        total: 1,
      );
      expect(pagination.copyWith().exerciseType, ExerciseType.cardio);
      expect(
        pagination.copyWith(exerciseType: const Nullable(null)).exerciseType,
        isNull,
      );

      final recordState = ExerciseRecordState.initial().copyWith(
        latestExerciseType: const Nullable(ExerciseType.cardio),
        error: const Nullable(
          ErrorState(type: 'operationFailure', description: 'Failed'),
        ),
        errorRecordType: const Nullable(ExerciseType.cardio),
      );
      expect(recordState.latestExerciseType, ExerciseType.cardio);
      expect(recordState.errorRecordType, ExerciseType.cardio);
      expect(
        recordState
            .copyWith(latestExerciseType: const Nullable(null))
            .latestExerciseType,
        isNull,
      );
      expect(
        recordState.copyWith(error: const Nullable(null)).errorRecordType,
        isNull,
      );
    });

    test('Workout and WorkoutRecord related models and DTOs support Nullable copyWith', () {
      const pic = PictureData(
        uri: 'file:///pic.jpg',
        storage: PictureStorage.files,
      );
      const vid = VideoData(
        uri: 'https://youtu.be/1',
        platform: VideoPlatform.youtube,
      );

      final workout = Workout.create(
        name: 'Push Day',
        difficulty: Difficulty.intermediate,
        description: 'Chest focus',
        picture: pic,
        video: vid,
        phase: WorkoutPhase.maxStrength,
      ).copyWith(id: const Nullable(1));
      expect(workout.copyWith().description, 'Chest focus');
      expect(workout.copyWith().phase, WorkoutPhase.maxStrength);
      expect(
        workout.copyWith(description: const Nullable(null)).description,
        isNull,
      );
      expect(workout.copyWith(picture: const Nullable(null)).picture, isNull);
      expect(workout.copyWith(video: const Nullable(null)).video, isNull);
      expect(workout.copyWith(phase: const Nullable(null)).phase, isNull);

      final workoutSet = WorkoutSet.create(
        workoutId: 1,
        workoutVersion: 1,
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        maxSets: 4,
        recommendedRestSecs: 90,
        maxRestSecs: 120,
      ).copyWith(id: const Nullable(2));
      expect(workoutSet.copyWith().maxSets, 4);
      expect(workoutSet.copyWith().maxRestSecs, 120);
      expect(
        workoutSet.copyWith(maxSets: const Nullable(null)).maxSets,
        isNull,
      );
      expect(
        workoutSet.copyWith(maxRestSecs: const Nullable(null)).maxRestSecs,
        isNull,
      );

      const diff = WorkoutSetExerciseDifficulty(
        type: WorkoutSetExerciseDifficultyType.rpe,
        value: 8,
      );
      final setExercise = WorkoutSetExercise.create(
        workoutId: 1,
        workoutVersion: 1,
        workoutSetId: 2,
        exerciseId: 10,
        position: 1,
        minReps: 8,
        maxReps: 12,
        difficulty: diff,
      ).copyWith(id: const Nullable(3));
      expect(setExercise.copyWith().maxReps, 12);
      expect(setExercise.copyWith().difficulty, diff);
      expect(
        setExercise.copyWith(maxReps: const Nullable(null)).maxReps,
        isNull,
      );
      expect(
        setExercise.copyWith(difficulty: const Nullable(null)).difficulty,
        isNull,
      );

      final option = WorkoutSetExerciseOption.create(
        workoutId: 1,
        workoutVersion: 1,
        workoutSetId: 2,
        workoutSetExerciseId: 3,
        exerciseId: 11,
        position: 1,
      ).copyWith(id: const Nullable(4));
      expect(option.copyWith().id, 4);
      expect(option.copyWith(id: const Nullable(null)).id, isNull);

      final optionDto = WorkoutSetExerciseOptionDto.fromModel(option);
      final setExerciseDto = WorkoutSetExerciseDto.fromModel(
        setExercise,
        options: [optionDto],
      );
      expect(setExerciseDto.copyWith().maxReps, 12);
      expect(
        setExerciseDto.copyWith(maxReps: const Nullable(null)).maxReps,
        isNull,
      );
      expect(
        setExerciseDto.copyWith(difficulty: const Nullable(null)).difficulty,
        isNull,
      );
      expect(
        setExerciseDto.copyWith(options: const Nullable(null)).options,
        isNull,
      );

      final setDto = WorkoutSetDto.fromModel(
        workoutSet,
        exercises: [setExerciseDto],
      );
      expect(setDto.copyWith(maxSets: const Nullable(null)).maxSets, isNull);
      expect(
        setDto.copyWith(maxRestSecs: const Nullable(null)).maxRestSecs,
        isNull,
      );
      expect(
        setDto.copyWith(exercises: const Nullable(null)).exercises,
        isNull,
      );

      final workoutDto = WorkoutDto.fromModel(workout, sets: [setDto]);
      expect(workoutDto.phase, WorkoutPhase.maxStrength);
      expect(workoutDto.copyWith().phase, WorkoutPhase.maxStrength);
      expect(
        workoutDto.copyWith(description: const Nullable(null)).description,
        isNull,
      );
      expect(workoutDto.copyWith(phase: const Nullable(null)).phase, isNull);
      expect(workoutDto.copyWith(sets: const Nullable(null)).sets, isNull);

      final workoutRecord = WorkoutRecord.create(
        workoutId: 1,
        version: 1,
        startedAt: 1700000000,
        completedAt: 1700003600,
        droppedAt: 1700001800,
      ).copyWith(id: const Nullable(5));
      expect(workoutRecord.copyWith().completedAt, 1700003600);
      expect(workoutRecord.copyWith().droppedAt, 1700001800);
      expect(
        workoutRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
      expect(
        workoutRecord.copyWith(droppedAt: const Nullable(null)).droppedAt,
        isNull,
      );

      final setRecord = WorkoutSetRecord.create(
        workoutSetId: 2,
        workoutRecordId: 5,
        setNumber: 1,
        startedAt: 1700000000,
        totalRestSecs: 90,
        completedAt: 1700000100,
      ).copyWith(id: const Nullable(6));
      expect(setRecord.copyWith().totalRestSecs, 90);
      expect(setRecord.copyWith().completedAt, 1700000100);
      expect(
        setRecord.copyWith(totalRestSecs: const Nullable(null)).totalRestSecs,
        isNull,
      );
      expect(
        setRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final exerciseRecord = WorkoutSetExerciseRecord.create(
        workoutSetExerciseId: 3,
        workoutRecordId: 5,
        workoutSetRecordId: 6,
        exerciseId: 10,
        position: 1,
        reps: 10,
        weightGrams: 60000,
        difficulty: diff,
      ).copyWith(id: const Nullable(7));
      expect(exerciseRecord.copyWith().id, 7);

      final exerciseRecordDto = WorkoutSetExerciseRecordDto.fromModel(
        exerciseRecord,
      );
      final setRecordDto = WorkoutSetRecordDto.fromModel(
        setRecord,
        setExerciseRecords: [exerciseRecordDto],
      );
      expect(
        setRecordDto
            .copyWith(totalRestSecs: const Nullable(null))
            .totalRestSecs,
        isNull,
      );
      expect(
        setRecordDto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final workoutRecordDto = WorkoutRecordDto.fromModel(
        workoutRecord,
        setRecords: [setRecordDto],
      );
      expect(
        workoutRecordDto
            .copyWith(completedAt: const Nullable(null))
            .completedAt,
        isNull,
      );
      expect(
        workoutRecordDto.copyWith(setRecords: const Nullable(null)).setRecords,
        isNull,
      );
    });

    test('WorkoutPlan and WorkoutPlanRecord related models and DTOs support Nullable copyWith', () {
      const pic = PictureData(
        uri: 'file:///pic.jpg',
        storage: PictureStorage.files,
      );

      final plan = WorkoutPlan.create(
        name: 'Strength Block',
        description: '4 week block',
        picture: pic,
        difficulty: Difficulty.intermediate,
        isFavorite: true,
      ).copyWith(id: const Nullable(1));
      expect(plan.copyWith().description, '4 week block');
      expect(
        plan.copyWith(description: const Nullable(null)).description,
        isNull,
      );
      expect(plan.copyWith(picture: const Nullable(null)).picture, isNull);

      final week = WorkoutPlanWeek.create(
        workoutPlanId: 1,
        planVersion: 1,
        startWeek: 1,
        endWeek: 4,
        phase: WorkoutPhase.maxStrength,
      ).copyWith(id: const Nullable(2));
      expect(week.copyWith().phase, WorkoutPhase.maxStrength);
      expect(week.copyWith(phase: const Nullable(null)).phase, isNull);

      final day = WorkoutPlanDay.create(
        workoutPlanId: 1,
        planVersion: 1,
        workoutPlanWeekId: 2,
        day: 1,
      ).copyWith(id: const Nullable(3));
      expect(day.copyWith().id, 3);
      expect(day.copyWith(id: const Nullable(null)).id, isNull);

      final planWorkout = WorkoutPlanWorkout.create(
        workoutPlanId: 1,
        planVersion: 1,
        workoutPlanWeekId: 2,
        workoutPlanDayId: 3,
        workoutId: 10,
        position: 1,
        timeOfDay: WorkoutTimeOfDay.morning,
      ).copyWith(id: const Nullable(4));
      expect(planWorkout.copyWith().id, 4);
      expect(planWorkout.copyWith().timeOfDay, WorkoutTimeOfDay.morning);
      expect(
        planWorkout.copyWith(timeOfDay: const Nullable(null)).timeOfDay,
        isNull,
      );

      final planWorkoutDto = WorkoutPlanWorkoutDto.fromModel(planWorkout);
      expect(
        planWorkoutDto.copyWith(timeOfDay: const Nullable(null)).timeOfDay,
        isNull,
      );

      final dayDto = WorkoutPlanDayDto.fromModel(
        day,
        planWorkouts: [planWorkoutDto],
      );
      expect(
        dayDto.copyWith(planWorkouts: const Nullable(null)).planWorkouts,
        isNull,
      );

      final weekDto = WorkoutPlanWeekDto.fromModel(week, days: [dayDto]);
      expect(weekDto.copyWith().phase, WorkoutPhase.maxStrength);
      expect(weekDto.copyWith(phase: const Nullable(null)).phase, isNull);

      final planDto = WorkoutPlanDto.fromModel(plan, weeks: [weekDto]);
      expect(
        planDto.copyWith(description: const Nullable(null)).description,
        isNull,
      );
      expect(planDto.copyWith(weeks: const Nullable(null)).weeks, isNull);

      final planRecord = WorkoutPlanRecord.create(
        1,
        workoutPlanVersion: 1,
        status: ProgressStatus.completed,
        currentWeek: 1,
        currentDay: 1,
        currentWorkoutPosition: 1,
        startedAt: 1700000000,
        completedAt: 1700086400,
      ).copyWith(id: const Nullable(5));
      expect(planRecord.copyWith().completedAt, 1700086400);
      expect(
        planRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final weekRecord =
          WorkoutPlanWeekRecord.create(
            workoutPlanRecordId: 5,
            workoutPlanWeekId: 2,
            week: 1,
            status: ProgressStatus.completed,
          ).copyWith(
            id: const Nullable(6),
            completedAt: const Nullable(1700086400),
          );
      expect(weekRecord.copyWith().completedAt, 1700086400);
      expect(
        weekRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final dayRecord =
          WorkoutPlanDayRecord.create(
            workoutPlanRecordId: 5,
            workoutPlanWeekRecordId: 6,
            workoutPlanDayId: 3,
            status: ProgressStatus.completed,
          ).copyWith(
            id: const Nullable(7),
            completedAt: const Nullable(1700086400),
          );
      expect(dayRecord.copyWith().completedAt, 1700086400);
      expect(
        dayRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final workoutRecord =
          WorkoutPlanWorkoutRecord.create(
            workoutPlanRecordId: 5,
            workoutPlanWeekRecordId: 6,
            workoutPlanDayRecordId: 7,
            workoutPlanWorkoutId: 4,
            workoutRecordId: 99,
            position: 1,
            status: ProgressStatus.completed,
          ).copyWith(
            id: const Nullable(8),
            completedAt: const Nullable(1700086400),
          );
      expect(workoutRecord.copyWith().completedAt, 1700086400);
      expect(
        workoutRecord.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final workoutRecordDto = WorkoutPlanWorkoutRecordDto.fromModel(
        workoutRecord,
      );
      expect(workoutRecordDto.copyWith().completedAt, isNotNull);
      expect(
        workoutRecordDto
            .copyWith(completedAt: const Nullable(null))
            .completedAt,
        isNull,
      );

      final dayRecordDto = WorkoutPlanDayRecordDto.fromModel(
        dayRecord,
        workouts: [workoutRecordDto],
      );
      expect(
        dayRecordDto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final weekRecordDto = WorkoutPlanWeekRecordDto.fromModel(
        weekRecord,
        days: [dayRecordDto],
      );
      expect(
        weekRecordDto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );

      final planRecordDto = WorkoutPlanRecordDto.fromModel(
        planRecord,
        weeks: [weekRecordDto],
      );
      expect(
        planRecordDto.copyWith(completedAt: const Nullable(null)).completedAt,
        isNull,
      );
    });

    test('WorkoutCardioSetDto, WorkoutCardioSetExerciseDto, and WorkoutDto.cardioSets can preserve and clear nullable fields', () {
      const cardioExercise = ExerciseDto(
        id: 11,
        name: 'Running',
        description: 'Outdoor run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        createdBy: CreatedBy.user,
      );
      const setExerciseDto = WorkoutCardioSetExerciseDto(
        id: 1,
        position: 1,
        exerciseId: 11,
        restSecs: 15,
        mode: CardioBaseMode.time,
        quantity: 600,
        exercise: cardioExercise,
      );
      expect(setExerciseDto.copyWith().exercise, cardioExercise);
      expect(
        setExerciseDto.copyWith(exercise: const Nullable(null)).exercise,
        isNull,
      );

      const setDto = WorkoutCardioSetDto(
        id: 2,
        position: 1,
        setType: CardioSetType.interval,
        restSecs: 60,
        rounds: 3,
        exercises: [setExerciseDto],
      );
      expect(setDto.copyWith().exercises, [setExerciseDto]);
      expect(
        setDto.copyWith(exercises: const Nullable(null)).exercises,
        isNull,
      );

      const workoutDto = WorkoutDto(
        id: 3,
        name: 'Tempo Run',
        muscleGroups: {},
        muscles: TargetMuscles(primary: {}, secondary: {}),
        difficulty: Difficulty.intermediate,
        version: 1,
        isFavorite: false,
        totalSets: 3,
        totalReps: 0,
        editorType: EditorType.cardio,
        createdBy: CreatedBy.user,
        cardioSets: [setDto],
      );
      expect(workoutDto.isCardio, isTrue);
      expect(workoutDto.copyWith().cardioSets, [setDto]);
      expect(
        workoutDto.copyWith(cardioSets: const Nullable(null)).cardioSets,
        isNull,
      );
    });
  });
}
