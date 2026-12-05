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

import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final service = ExerciseRepository.create();

  Future<int> createExercise(
    Database db, {
    required String name,
    required MuscleGroup muscleGroup,
    required Difficulty difficulty,
    required bool isFavorite,
    CreatedBy createdBy = CreatedBy.user,
  }) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: name,
        difficulty: difficulty,
        isFavorite: isFavorite,
        createdBy: createdBy,
      ),
      details: StrengthExerciseDetails(
        muscleGroup: muscleGroup,
        muscles: const TargetMuscles(primary: {}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  test(
    'filters exercises by createdBy and retains filter across pages',
    () async {
      final db = await testDatabase.db;
      await createExercise(
        db,
        name: 'User Press',
        muscleGroup: MuscleGroup.push,
        difficulty: Difficulty.beginner,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      await createExercise(
        db,
        name: 'User Row',
        muscleGroup: MuscleGroup.pull,
        difficulty: Difficulty.beginner,
        isFavorite: false,
        createdBy: CreatedBy.user,
      );
      await createExercise(
        db,
        name: 'System Squat',
        muscleGroup: MuscleGroup.legs,
        difficulty: Difficulty.beginner,
        isFavorite: false,
        createdBy: CreatedBy.system,
      );

      final cubit = ExerciseCubit(exerciseRepository: service);
      addTearDown(cubit.close);
      await cubit.getExercises(createdBy: CreatedBy.user, limit: 1, offset: 0);
      expect(cubit.state.exercises, hasLength(1));
      expect(cubit.state.exercisePagination.total, 2);
      expect(cubit.state.exercisePagination.createdBy, CreatedBy.user);

      await cubit.getExercises(
        createdBy: cubit.state.exercisePagination.createdBy,
        limit: 1,
        offset: 1,
      );
      expect(cubit.state.exercises, hasLength(2));
      expect(
        cubit.state.exercises.every(
          (exercise) => exercise.createdBy == CreatedBy.user,
        ),
        isTrue,
      );
      expect(cubit.state.exercisePagination.createdBy, CreatedBy.user);
    },
  );

  test('filters equipments by isFavorite and createdBy and retains filters across pages', () async {
    final db = await testDatabase.db;
    Future<int> createEquipment({
      required String name,
      required bool isFavorite,
      required CreatedBy createdBy,
    }) {
      return db.insert(
        Equipment.table,
        Equipment.create(
          name: name,
          isFavorite: isFavorite,
          createdBy: createdBy,
        ).toMap(),
      );
    }

    await createEquipment(
      name: 'User Fav Barbell',
      isFavorite: true,
      createdBy: CreatedBy.user,
    );
    await createEquipment(
      name: 'User Fav Dumbbell',
      isFavorite: true,
      createdBy: CreatedBy.user,
    );
    await createEquipment(
      name: 'User NonFav Kettlebell',
      isFavorite: false,
      createdBy: CreatedBy.user,
    );
    await createEquipment(
      name: 'System Fav Cable',
      isFavorite: true,
      createdBy: CreatedBy.system,
    );

    final favOnly = await service.getEquipments(isFavorite: true);
    expect(favOnly.isOk(), isTrue);
    expect(favOnly.value.total, 3);
    expect(favOnly.value.data.every((e) => e.isFavorite), isTrue);

    final userOnly = await service.getEquipments(createdBy: CreatedBy.user);
    expect(userOnly.isOk(), isTrue);
    expect(userOnly.value.total, 3);
    expect(
      userOnly.value.data.every((e) => e.createdBy == CreatedBy.user),
      isTrue,
    );

    final cubit = ExerciseCubit(exerciseRepository: service);
    addTearDown(cubit.close);

    await cubit.getEquipments(
      isFavorite: true,
      createdBy: CreatedBy.user,
      limit: 1,
      offset: 0,
    );
    expect(cubit.state.equipments, hasLength(1));
    expect(cubit.state.equipmentPagination.total, 2);
    expect(cubit.state.equipmentPagination.isFavorite, isTrue);
    expect(cubit.state.equipmentPagination.createdBy, CreatedBy.user);

    await cubit.getEquipments(
      name: cubit.state.equipmentPagination.name,
      isFavorite: cubit.state.equipmentPagination.isFavorite,
      createdBy: cubit.state.equipmentPagination.createdBy,
      limit: 1,
      offset: 1,
    );
    expect(cubit.state.equipments, hasLength(2));
    expect(
      cubit.state.equipments.every(
        (e) => e.isFavorite && e.createdBy == CreatedBy.user,
      ),
      isTrue,
    );

    // Re-fetch with limit 10, then create a non-favorite equipment while favorite filter is active.
    await cubit.getEquipments(
      isFavorite: true,
      createdBy: CreatedBy.user,
      limit: 10,
      offset: 0,
    );
    await cubit.createEquipment(
      const EquipmentInput(name: 'User NonFav Bench', isFavorite: false),
    );
    expect(cubit.state.equipments, hasLength(2));
    expect(cubit.state.equipmentPagination.total, 2);
    expect(cubit.state.equipmentPagination.isFavorite, isTrue);
    expect(cubit.state.equipmentPagination.createdBy, CreatedBy.user);

    // Creating a matching equipment adds it under the active filters.
    await cubit.createEquipment(
      const EquipmentInput(name: 'User Fav Kettlebell', isFavorite: true),
    );
    expect(cubit.state.equipments, hasLength(3));
    expect(cubit.state.equipmentPagination.total, 3);

    // Clearing filters resets pagination state.
    await cubit.getEquipments(
      name: '',
      isFavorite: false,
      createdBy: null,
      limit: 10,
      offset: 0,
    );
    expect(cubit.state.equipmentPagination.isFavorite, isFalse);
    expect(cubit.state.equipmentPagination.createdBy, isNull);
    expect(cubit.state.equipmentPagination.total, 6);
  });

  test(
    'combines equipment with other filters and reports filtered totals',
    () async {
      final db = await testDatabase.db;
      final barbellId = await db.insert(
        Equipment.table,
        Equipment.create(name: 'Barbell').toMap(),
      );
      final dumbbellId = await db.insert(
        Equipment.table,
        Equipment.create(name: 'Dumbbell').toMap(),
      );
      final benchPressId = await createExercise(
        db,
        name: 'Bench Press',
        muscleGroup: MuscleGroup.push,
        difficulty: Difficulty.beginner,
        isFavorite: true,
      );
      final flyId = await createExercise(
        db,
        name: 'Dumbbell Fly',
        muscleGroup: MuscleGroup.push,
        difficulty: Difficulty.beginner,
        isFavorite: true,
      );
      final rowId = await createExercise(
        db,
        name: 'Barbell Row',
        muscleGroup: MuscleGroup.pull,
        difficulty: Difficulty.intermediate,
        isFavorite: false,
      );
      for (final relation in [
        ExerciseEquipment.create(
          exerciseId: benchPressId,
          equipmentId: barbellId,
        ),
        ExerciseEquipment.create(exerciseId: rowId, equipmentId: barbellId),
        ExerciseEquipment.create(exerciseId: flyId, equipmentId: dumbbellId),
      ]) {
        await db.insert(ExerciseEquipment.table, relation.toMap());
      }

      final combined = await service.getExercises(
        equipmentId: barbellId,
        muscleGroup: MuscleGroup.push,
        difficulty: Difficulty.beginner,
        isFavorite: true,
      );
      expect(combined.isOk(), isTrue);
      expect(combined.value.total, 1);
      expect(combined.value.data.single.name, 'Bench Press');

      final firstPage = await service.getExercises(
        equipmentId: barbellId,
        limit: 1,
        offset: 0,
      );
      final secondPage = await service.getExercises(
        equipmentId: barbellId,
        limit: 1,
        offset: 1,
      );
      expect(firstPage.value.total, 2);
      expect(secondPage.value.total, 2);
      expect(
        {firstPage.value.data.single.id, secondPage.value.data.single.id},
        {benchPressId, rowId},
      );
    },
  );

  test('equipment, exercise, and exercise-record PUT replace fields and clear omitted nullable values', () async {
    final exerciseCubit = ExerciseCubit(
      exerciseRepository: ExerciseRepository.create(),
    );
    final recordCubit = ExerciseRecordCubit(
      exerciseRecordRepository: ExerciseRecordRepository.create(),
    );
    addTearDown(exerciseCubit.close);
    addTearDown(recordCubit.close);

    await exerciseCubit.createEquipment(
      const EquipmentInput(
        name: 'Barbell',
        picture: Nullable(
          PictureData(
            uri: 'file:///barbell.jpg',
            storage: PictureStorage.files,
          ),
        ),
        isFavorite: true,
      ),
    );
    final createdEquipment = exerciseCubit.state.selectedEquipment!.equipment;
    expect(createdEquipment.picture?.uri, 'file:///barbell.jpg');
    expect(createdEquipment.isFavorite, isTrue);

    await exerciseCubit.updateEquipment(
      createdEquipment.id,
      const EquipmentInput(name: 'Olympic Barbell'),
    );
    final updatedEquipment = exerciseCubit.state.selectedEquipment!.equipment;
    expect(updatedEquipment.name, 'Olympic Barbell');
    expect(updatedEquipment.picture, isNull);
    expect(updatedEquipment.isFavorite, isFalse);

    await exerciseCubit.createExercise(
      ExerciseInput(
        name: 'Bench Press',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {updatedEquipment.id},
        description: const Nullable('Flat bench press'),
        difficulty: const Nullable(Difficulty.intermediate),
        isFavorite: true,
      ),
    );
    final createdExercise = exerciseCubit.state.selectedExercise!;
    expect(createdExercise.description, 'Flat bench press');
    expect(createdExercise.difficulty, Difficulty.intermediate);
    expect(createdExercise.equipments, hasLength(1));

    await exerciseCubit.updateExercise(
      createdExercise.id,
      const ExerciseInput(
        name: 'Push-Up',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ),
    );
    final updatedExercise = exerciseCubit.state.selectedExercise!;
    expect(updatedExercise.name, 'Push-Up');
    expect(updatedExercise.description, isEmpty);
    expect(updatedExercise.difficulty, isNull);
    expect(updatedExercise.isFavorite, isFalse);
    expect(updatedExercise.equipments, isEmpty);
    expect(
      (await service.getExercise(createdExercise.id)).value.equipments,
      isEmpty,
    );

    await recordCubit.createExerciseRecord(
      ExerciseRecordInput(
        exerciseId: updatedExercise.id,
        details: StrengthExerciseRecordDetails.create(weight: 80000, reps: 5),
        recordDate: DateTime(2026, 10, 10),
        picture: const Nullable(
          PictureData(uri: 'file:///lift.jpg', storage: PictureStorage.files),
        ),
      ),
    );
    final createdRecord = recordCubit.state.selectedExerciseRecord!;
    expect(createdRecord.picture?.uri, 'file:///lift.jpg');

    await recordCubit.updateExerciseRecord(
      createdRecord.id,
      ExerciseRecordInput(
        exerciseId: updatedExercise.id,
        details: StrengthExerciseRecordDetails.create(weight: 85000, reps: 6),
        recordDate: DateTime(2026, 10, 11),
      ),
    );
    final updatedRecord = recordCubit.state.selectedExerciseRecord!;
    final updatedDetails = updatedRecord
        .getDetails<StrengthExerciseRecordDetails>();
    expect(updatedDetails?.weight, 85000);
    expect(updatedDetails?.reps, 6);
    expect(updatedRecord.picture, isNull);
    expect(
      (await ExerciseRecordRepository.create().getExerciseRecord(
        createdRecord.id,
      )).value.picture,
      isNull,
    );
  });

  test('filters strength exercises by muscleGroup in strength_exercises and excludes cardio exercises', () async {
    final db = await testDatabase.db;
    await createExercise(
      db,
      name: 'Push Press',
      muscleGroup: MuscleGroup.push,
      difficulty: Difficulty.beginner,
      isFavorite: false,
    );
    await createExercise(
      db,
      name: 'Pull Up',
      muscleGroup: MuscleGroup.pull,
      difficulty: Difficulty.intermediate,
      isFavorite: false,
    );
    await insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: 'Treadmill Run',
        type: ExerciseType.cardio,
        difficulty: Difficulty.beginner,
      ),
      details: const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      ),
    );

    final paginatedPush = await service.getExercises(
      type: ExerciseType.strength,
      muscleGroup: MuscleGroup.push,
    );
    expect(paginatedPush.isOk(), isTrue);
    expect(paginatedPush.value.total, 1);
    expect(paginatedPush.value.data.single.name, 'Push Press');
    expect(
      paginatedPush.value.data.single
          .getDetails<StrengthExerciseDetails>()
          ?.muscleGroup,
      MuscleGroup.push,
    );

    final allPull = await service.getAllExercises(
      type: ExerciseType.strength,
      muscleGroup: MuscleGroup.pull,
    );
    expect(allPull.isOk(), isTrue);
    expect(allPull.value, hasLength(1));
    expect(allPull.value.single.name, 'Pull Up');
    expect(
      allPull.value.single.getDetails<StrengthExerciseDetails>()?.muscleGroup,
      MuscleGroup.pull,
    );
  });

  test('createExercise and updateExercise persist and round-trip StrengthExerciseDetails fields', () async {
    final created = await service.createExercise(
      const ExerciseInput(
        name: 'Assisted Dip',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.triceps},
            secondary: {Muscle.chest},
          ),
          weightProgress: ExerciseWeightProgress.negative,
        ),
      ),
    );
    expect(created.isOk(), isTrue);
    expect(created.value.type, ExerciseType.strength);
    expect(created.value.getDetails<CardioExerciseDetails>(), isNull);
    final createdDetails = created.value.getDetails<StrengthExerciseDetails>()!;
    expect(createdDetails.muscleGroup, MuscleGroup.push);
    expect(createdDetails.muscles.primary, {Muscle.triceps});
    expect(createdDetails.muscles.secondary, {Muscle.chest});
    expect(createdDetails.weightProgress, ExerciseWeightProgress.negative);

    final fetched = await service.getExercise(created.value.id);
    expect(fetched.isOk(), isTrue);
    final fetchedDetails = fetched.value.getDetails<StrengthExerciseDetails>()!;
    expect(fetchedDetails.muscleGroup, MuscleGroup.push);
    expect(fetchedDetails.muscles.primary, {Muscle.triceps});
    expect(fetchedDetails.muscles.secondary, {Muscle.chest});
    expect(fetchedDetails.weightProgress, ExerciseWeightProgress.negative);

    final updated = await service.updateExercise(
      created.value.id,
      const ExerciseInput(
        name: 'Weighted Pull-Up',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.pull,
          muscles: TargetMuscles(
            primary: {Muscle.lats},
            secondary: {Muscle.biceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ),
    );
    expect(updated.isOk(), isTrue);
    final updatedDetails = updated.value.getDetails<StrengthExerciseDetails>()!;
    expect(updatedDetails.muscleGroup, MuscleGroup.pull);
    expect(updatedDetails.muscles.primary, {Muscle.lats});
    expect(updatedDetails.muscles.secondary, {Muscle.biceps});
    expect(updatedDetails.weightProgress, ExerciseWeightProgress.positive);

    final refetched = await service.getExercise(created.value.id);
    expect(refetched.isOk(), isTrue);
    final refetchedDetails = refetched.value
        .getDetails<StrengthExerciseDetails>()!;
    expect(refetchedDetails.muscleGroup, MuscleGroup.pull);
    expect(refetchedDetails.muscles.primary, {Muscle.lats});
    expect(refetchedDetails.muscles.secondary, {Muscle.biceps});
    expect(refetchedDetails.weightProgress, ExerciseWeightProgress.positive);
  });

  test('supports full offline CRUD for cardio exercises including equipment and unit trimming', () async {
    final db = await testDatabase.db;
    final treadmillId = await db.insert(
      Equipment.table,
      Equipment.create(name: 'Treadmill').toMap(),
    );
    final jumpRopeId = await db.insert(
      Equipment.table,
      Equipment.create(name: 'Jump Rope').toMap(),
    );

    final created = await service.createExercise(
      ExerciseInput(
        name: 'Outdoor Run',
        description: const Nullable('Steady pace running'),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: '  km  ',
        ),
        equipmentIds: {treadmillId},
        difficulty: const Nullable(Difficulty.beginner),
        isFavorite: true,
      ),
    );
    expect(created.isOk(), isTrue);
    expect(created.value.type, ExerciseType.cardio);
    expect(created.value.getDetails<StrengthExerciseDetails>(), isNull);
    final createdCardio = created.value.getDetails<CardioExerciseDetails>()!;
    expect(createdCardio.defaultMode, CardioBaseMode.time);
    expect(createdCardio.unitType, CardioUnitType.distance);
    expect(createdCardio.unit, 'km');
    expect(created.value.equipments?.map((e) => e.id), [treadmillId]);

    final fetched = await service.getExercise(created.value.id);
    expect(fetched.isOk(), isTrue);
    expect(fetched.value.type, ExerciseType.cardio);
    expect(fetched.value.getDetails<CardioExerciseDetails>(), createdCardio);

    final updated = await service.updateExercise(
      created.value.id,
      ExerciseInput(
        name: 'Double Unders',
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.action,
          unit: ' jumps ',
        ),
        equipmentIds: {jumpRopeId},
        difficulty: const Nullable(Difficulty.advanced),
        isFavorite: false,
      ),
    );
    expect(updated.isOk(), isTrue);
    final updatedCardio = updated.value.getDetails<CardioExerciseDetails>()!;
    expect(updated.value.name, 'Double Unders');
    expect(updatedCardio.defaultMode, CardioBaseMode.units);
    expect(updatedCardio.unitType, CardioUnitType.action);
    expect(updatedCardio.unit, 'jumps');
    expect(updated.value.equipments?.map((e) => e.id), [jumpRopeId]);

    final deleted = await service.deleteExercise(created.value.id);
    expect(deleted.isOk(), isTrue);

    final afterDelete = await service.getExercise(created.value.id);
    expect(afterDelete.isErr(), isTrue);
    expect(afterDelete.error.type, SingleErrorTypes.notFound);
  });

  test('filters cardio exercises by type, mode, unitType, and shared filters across repository and cubit', () async {
    final db = await testDatabase.db;
    final rowerId = await db.insert(
      Equipment.table,
      Equipment.create(name: 'Rower').toMap(),
    );

    await createExercise(
      db,
      name: 'Barbell Squat',
      muscleGroup: MuscleGroup.legs,
      difficulty: Difficulty.intermediate,
      isFavorite: true,
    );

    final rowCardio = await service.createExercise(
      ExerciseInput(
        name: 'Rowing Sprint',
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        equipmentIds: {rowerId},
        difficulty: const Nullable(Difficulty.intermediate),
        isFavorite: true,
      ),
    );
    expect(rowCardio.isOk(), isTrue);

    final jumpCardio = await service.createExercise(
      const ExerciseInput(
        name: 'Jump Rope Conditioning',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.action,
          unit: 'steps',
        ),
        difficulty: Nullable(Difficulty.beginner),
        isFavorite: false,
      ),
      CreatedBy.system,
    );
    expect(jumpCardio.isOk(), isTrue);

    final cardioOnly = await service.getExercises(type: ExerciseType.cardio);
    expect(cardioOnly.isOk(), isTrue);
    expect(cardioOnly.value.total, 2);
    expect(
      cardioOnly.value.data.every((e) => e.type == ExerciseType.cardio),
      isTrue,
    );

    final strengthOnly = await service.getExercises(
      type: ExerciseType.strength,
    );
    expect(strengthOnly.isOk(), isTrue);
    expect(strengthOnly.value.total, 1);
    expect(strengthOnly.value.data.single.name, 'Barbell Squat');

    final combinedCardio = await service.getExercises(
      name: 'Row',
      type: ExerciseType.cardio,
      cardioBaseMode: CardioBaseMode.units,
      cardioUnitType: CardioUnitType.distance,
      equipmentId: rowerId,
      difficulty: Difficulty.intermediate,
      isFavorite: true,
      createdBy: CreatedBy.user,
    );
    expect(combinedCardio.isOk(), isTrue);
    expect(combinedCardio.value.total, 1);
    expect(combinedCardio.value.data.single.name, 'Rowing Sprint');

    final allTimeAction = await service.getAllExercises(
      type: ExerciseType.cardio,
      cardioBaseMode: CardioBaseMode.time,
      cardioUnitType: CardioUnitType.action,
    );
    expect(allTimeAction.isOk(), isTrue);
    expect(allTimeAction.value, hasLength(1));
    expect(allTimeAction.value.single.name, 'Jump Rope Conditioning');

    final cubit = ExerciseCubit(exerciseRepository: service);
    addTearDown(cubit.close);
    await cubit.getExercises(
      type: ExerciseType.cardio,
      muscleGroup: MuscleGroup.push,
      cardioBaseMode: CardioBaseMode.units,
      cardioUnitType: CardioUnitType.distance,
      limit: 20,
      offset: 0,
    );
    expect(cubit.state.exercisePagination.type, ExerciseType.cardio);
    expect(cubit.state.exercisePagination.muscleGroup, isNull);
    expect(cubit.state.exercisePagination.cardioBaseMode, CardioBaseMode.units);
    expect(
      cubit.state.exercisePagination.cardioUnitType,
      CardioUnitType.distance,
    );
    expect(cubit.state.exercises, hasLength(1));
    expect(cubit.state.exercises.single.name, 'Rowing Sprint');

    // Browse page 2 of cardio exercises (offset: 1), then fetch selection
    // strength exercises; cardio list pagination/limit must remain untouched.
    await cubit.getExercises(type: ExerciseType.cardio, limit: 1, offset: 0);
    await cubit.getExercises(type: ExerciseType.cardio, limit: 1, offset: 1);
    expect(cubit.state.exercisePagination.offset, 1);
    expect(cubit.state.exercisePagination.limit, 1);

    await cubit.getSelectionExercises(type: ExerciseType.strength);
    expect(cubit.state.exerciseSelection, hasLength(1));
    expect(cubit.state.exerciseSelection.single.name, 'Barbell Squat');
    expect(cubit.state.exercisePagination.type, ExerciseType.cardio);
    expect(cubit.state.exercisePagination.offset, 1);
    expect(cubit.state.exercisePagination.limit, 1);
    expect(cubit.state.exercises, hasLength(2));

    // Switching list type without passing offset resets offset to 0.
    await cubit.getExercises(type: ExerciseType.strength, limit: 20);
    expect(cubit.state.exercisePagination.type, ExerciseType.strength);
    expect(cubit.state.exercisePagination.offset, 0);
    expect(cubit.state.exercises, hasLength(1));
    expect(cubit.state.exercises.single.name, 'Barbell Squat');
  });

  test(
    'rejects blank cardio unit and rejects changing exercise type on update',
    () async {
      final blankCreate = await service.createExercise(
        const ExerciseInput(
          name: 'Invalid Cardio',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: '   ',
          ),
        ),
      );
      expect(blankCreate.isErr(), isTrue);
      expect(blankCreate.error.type, SingleErrorTypes.invalidInput);

      final validStrength = await service.createExercise(
        const ExerciseInput(
          name: 'Overhead Press',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.shoulders}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(validStrength.isOk(), isTrue);

      final strengthToCardio = await service.updateExercise(
        validStrength.value.id,
        const ExerciseInput(
          name: 'Overhead Press',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        ),
      );
      expect(strengthToCardio.isErr(), isTrue);
      expect(strengthToCardio.error.type, SingleErrorTypes.invalidInput);

      final validCardio = await service.createExercise(
        const ExerciseInput(
          name: 'Cycling',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        ),
      );
      expect(validCardio.isOk(), isTrue);

      final blankUpdate = await service.updateExercise(
        validCardio.value.id,
        const ExerciseInput(
          name: 'Cycling',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: '',
          ),
        ),
      );
      expect(blankUpdate.isErr(), isTrue);
      expect(blankUpdate.error.type, SingleErrorTypes.invalidInput);

      final cardioToStrength = await service.updateExercise(
        validCardio.value.id,
        const ExerciseInput(
          name: 'Cycling',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.legs,
            muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(cardioToStrength.isErr(), isTrue);
      expect(cardioToStrength.error.type, SingleErrorTypes.invalidInput);
    },
  );

  test('locks cardio unit and unitType once referenced by a workout or history record while still allowing other edits', () async {
    final workoutRepository = WorkoutRepository.create();
    final workoutRecordRepository = WorkoutRecordRepository.create();

    final createdRun = await service.createExercise(
      const ExerciseInput(
        name: '5K Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      ),
    );
    expect(createdRun.isOk(), isTrue);
    expect(createdRun.value.isCardioUnitLocked, isFalse);

    final createdBike = await service.createExercise(
      const ExerciseInput(
        name: 'Assault Bike',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.action,
          unit: 'cal',
        ),
      ),
    );
    expect(createdBike.isOk(), isTrue);

    final initialFetch = await service.getExercise(createdRun.value.id);
    expect(initialFetch.isOk(), isTrue);
    expect(initialFetch.value.isCardioUnitLocked, isFalse);

    // Reference the run exercise in a cardio workout template.
    final createdWorkout = await workoutRepository.createWorkout(
      const WorkoutInput(
        name: 'Morning Run',
        difficulty: Difficulty.beginner,
        isFavorite: false,
        editorType: EditorType.cardio,
      ),
    );
    expect(createdWorkout.isOk(), isTrue);

    final savedSets = await workoutRepository.batchUpsertCardioWorkoutSets(
      workoutId: createdWorkout.value.id,
      inputs: [
        WorkoutCardioSetUpsertInput(
          position: 1,
          setType: CardioSetType.constant,
          restSecs: 0,
          rounds: 1,
          exercises: [
            WorkoutCardioSetExerciseUpsertInput(
              exerciseId: createdRun.value.id,
              position: 1,
              mode: CardioBaseMode.units,
              quantity: 5,
              restSecs: 0,
            ),
          ],
        ),
      ],
    );
    expect(savedSets.isOk(), isTrue);

    // Exercise detail and favorite toggle report locked cardio unit fields.
    final lockedFetch = await service.getExercise(createdRun.value.id);
    expect(lockedFetch.isOk(), isTrue);
    expect(lockedFetch.value.isCardioUnitLocked, isTrue);

    final favResult = await service.updateExerciseFavorite(
      createdRun.value.id,
      true,
    );
    expect(favResult.isOk(), isTrue);
    expect(favResult.value.isCardioUnitLocked, isTrue);

    // Changing unit is rejected and leaves stored details intact.
    final unitChange = await service.updateExercise(
      createdRun.value.id,
      const ExerciseInput(
        name: '5K Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
      ),
    );
    expect(unitChange.isErr(), isTrue);
    expect(unitChange.error.type, SingleErrorTypes.invalidInput);

    // Changing unitType is rejected and leaves stored details intact.
    final unitTypeChange = await service.updateExercise(
      createdRun.value.id,
      const ExerciseInput(
        name: '5K Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.action,
          unit: 'km',
        ),
      ),
    );
    expect(unitTypeChange.isErr(), isTrue);
    expect(unitTypeChange.error.type, SingleErrorTypes.invalidInput);

    // Editing name, description, and defaultMode with unchanged unit/unitType succeeds.
    final allowedUpdate = await service.updateExercise(
      createdRun.value.id,
      const ExerciseInput(
        name: 'Outdoor 5K Run',
        description: Nullable('Easy tempo pace'),
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: '  km  ',
        ),
        isFavorite: true,
      ),
    );
    expect(allowedUpdate.isOk(), isTrue);
    expect(allowedUpdate.value.name, 'Outdoor 5K Run');
    expect(allowedUpdate.value.isCardioUnitLocked, isTrue);
    expect(
      allowedUpdate.value.getDetails<CardioExerciseDetails>(),
      const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      ),
    );

    // Log a workout record, then update the workout to a new version that removes the run exercise.
    // Historical records still reference the run exercise, so its unit remains locked.
    final savedSet = savedSets.value.cardioSets!.single;
    final savedSetExercise = savedSet.exercises!.single;
    final start = DateTime(2026, 12, 1, 8, 0);
    final end = DateTime(2026, 12, 1, 8, 25);
    final recordResult = await workoutRecordRepository.batchCreateWorkoutRecord(
      WorkoutRecordBatchInput(
        workoutId: createdWorkout.value.id,
        version: savedSets.value.version,
        startedAt: start,
        completedAt: end,
        cardioSets: [
          WorkoutCardioSetRecordBatchInput(
            workoutCardioSetId: savedSet.id,
            roundNumber: 1,
            startedAt: start,
            completedAt: end,
            totalRestSecs: 0,
            exercises: [
              WorkoutCardioSetExerciseRecordBatchInput(
                workoutCardioSetExerciseId: savedSetExercise.id,
                exerciseId: createdRun.value.id,
                position: 1,
                mode: CardioBaseMode.units,
                quantity: 5,
                durationSecs: 1500,
                restSecs: 0,
                rpe: 7,
              ),
            ],
          ),
        ],
      ),
    );
    expect(recordResult.isOk(), isTrue);

    final v2Sets = await workoutRepository.batchUpsertCardioWorkoutSets(
      workoutId: createdWorkout.value.id,
      inputs: [
        WorkoutCardioSetUpsertInput(
          position: 1,
          setType: CardioSetType.constant,
          restSecs: 0,
          rounds: 1,
          exercises: [
            WorkoutCardioSetExerciseUpsertInput(
              exerciseId: createdBike.value.id,
              position: 1,
              mode: CardioBaseMode.time,
              quantity: 600,
              restSecs: 0,
            ),
          ],
        ),
      ],
    );
    expect(v2Sets.isOk(), isTrue);

    final stillLocked = await service.getExercise(createdRun.value.id);
    expect(stillLocked.isOk(), isTrue);
    expect(stillLocked.value.isCardioUnitLocked, isTrue);

    final stillRejected = await service.updateExercise(
      createdRun.value.id,
      const ExerciseInput(
        name: 'Outdoor 5K Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'mi',
        ),
      ),
    );
    expect(stillRejected.isErr(), isTrue);
    expect(stillRejected.error.type, SingleErrorTypes.invalidInput);

    // Once the referencing workout (and its cascaded records) is deleted, unit editing unlocks.
    final deletedWorkout = await workoutRepository.deleteWorkout(
      createdWorkout.value.id,
    );
    expect(deletedWorkout.isOk(), isTrue);

    final unlockedFetch = await service.getExercise(createdRun.value.id);
    expect(unlockedFetch.isOk(), isTrue);
    expect(unlockedFetch.value.isCardioUnitLocked, isFalse);

    final unlockedUpdate = await service.updateExercise(
      createdRun.value.id,
      const ExerciseInput(
        name: 'Outdoor 5K Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'mi',
        ),
      ),
    );
    expect(unlockedUpdate.isOk(), isTrue);
    expect(unlockedUpdate.value.isCardioUnitLocked, isFalse);
    expect(
      unlockedUpdate.value.getDetails<CardioExerciseDetails>()?.unit,
      'mi',
    );
  });

  test('exercises schema omits details column and exposes strength_exercises and cardio_exercises tables', () async {
    final db = await testDatabase.db;

    final exerciseColumns = (await db.rawQuery(
      'PRAGMA table_info(${Exercise.table})',
    )).map((row) => row['name'] as String).toSet();
    expect(exerciseColumns, isNot(contains('details')));
    expect(exerciseColumns, contains(ExerciseColumns.type.value));

    final strengthColumns = (await db.rawQuery(
      'PRAGMA table_info(${StrengthExercise.table})',
    )).map((row) => row['name'] as String).toSet();
    expect(
      strengthColumns,
      containsAll([
        StrengthExerciseColumns.id.value,
        StrengthExerciseColumns.exerciseId.value,
        StrengthExerciseColumns.muscleGroup.value,
        StrengthExerciseColumns.muscles.value,
        StrengthExerciseColumns.weightProgress.value,
        StrengthExerciseColumns.createdAt.value,
        StrengthExerciseColumns.updatedAt.value,
      ]),
    );

    final cardioColumns = (await db.rawQuery(
      'PRAGMA table_info(${CardioExercise.table})',
    )).map((row) => row['name'] as String).toSet();
    expect(
      cardioColumns,
      containsAll([
        CardioExerciseColumns.id.value,
        CardioExerciseColumns.exerciseId.value,
        CardioExerciseColumns.defaultMode.value,
        CardioExerciseColumns.unitType.value,
        CardioExerciseColumns.unit.value,
        CardioExerciseColumns.createdAt.value,
        CardioExerciseColumns.updatedAt.value,
      ]),
    );
  });

  test('strength_exercises and cardio_exercises rows are persisted, updated, and cascaded on delete', () async {
    final db = await testDatabase.db;

    final strength = await service.createExercise(
      const ExerciseInput(
        name: 'Incline Dumbbell Press',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.shoulders, Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ),
    );
    expect(strength.isOk(), isTrue);

    final cardio = await service.createExercise(
      const ExerciseInput(
        name: 'Stair Climber',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.action,
          unit: 'floors',
        ),
      ),
    );
    expect(cardio.isOk(), isTrue);

    var strengthRows = await db.query(
      StrengthExercise.table,
      where: StrengthExerciseColumns.exerciseId.equal,
      whereArgs: [strength.value.id],
    );
    expect(strengthRows, hasLength(1));
    expect(
      StrengthExercise.fromMap(strengthRows.single).toDetails(),
      const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.shoulders, Muscle.triceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
    expect(
      await db.query(
        CardioExercise.table,
        where: CardioExerciseColumns.exerciseId.equal,
        whereArgs: [strength.value.id],
      ),
      isEmpty,
    );

    var cardioRows = await db.query(
      CardioExercise.table,
      where: CardioExerciseColumns.exerciseId.equal,
      whereArgs: [cardio.value.id],
    );
    expect(cardioRows, hasLength(1));
    expect(
      CardioExercise.fromMap(cardioRows.single).toDetails(),
      const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.action,
        unit: 'floors',
      ),
    );
    expect(
      await db.query(
        StrengthExercise.table,
        where: StrengthExerciseColumns.exerciseId.equal,
        whereArgs: [cardio.value.id],
      ),
      isEmpty,
    );

    final updatedStrength = await service.updateExercise(
      strength.value.id,
      const ExerciseInput(
        name: 'Decline Press',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.negative,
        ),
      ),
    );
    expect(updatedStrength.isOk(), isTrue);

    strengthRows = await db.query(
      StrengthExercise.table,
      where: StrengthExerciseColumns.exerciseId.equal,
      whereArgs: [strength.value.id],
    );
    expect(strengthRows, hasLength(1));
    expect(
      StrengthExercise.fromMap(strengthRows.single).weightProgress,
      ExerciseWeightProgress.negative,
    );

    expect((await service.deleteExercise(strength.value.id)).isOk(), isTrue);
    expect((await service.deleteExercise(cardio.value.id)).isOk(), isTrue);

    expect(
      await db.query(
        StrengthExercise.table,
        where: StrengthExerciseColumns.exerciseId.equal,
        whereArgs: [strength.value.id],
      ),
      isEmpty,
    );
    expect(
      await db.query(
        CardioExercise.table,
        where: CardioExerciseColumns.exerciseId.equal,
        whereArgs: [cardio.value.id],
      ),
      isEmpty,
    );
  });

  test(
    'returns operationFailure when an exercise is missing its subtype row',
    () async {
      final db = await testDatabase.db;
      final orphanStrengthId = await db.insert(
        Exercise.table,
        Exercise.create(
          name: 'Orphan Strength',
          type: ExerciseType.strength,
        ).toMap(),
      );

      final singleResult = await service.getExercise(orphanStrengthId);
      expect(singleResult.isErr(), isTrue);
      expect(singleResult.error.type, SingleErrorTypes.operationFailure);

      final listResult = await service.getExercises(
        type: ExerciseType.strength,
      );
      expect(listResult.isErr(), isTrue);
      expect(listResult.error.type, OperationErrorTypes.operationFailure);

      final allResult = await service.getAllExercises(
        type: ExerciseType.strength,
      );
      expect(allResult.isErr(), isTrue);
      expect(allResult.error.type, OperationErrorTypes.operationFailure);

      await db.delete(
        Exercise.table,
        where: ExerciseColumns.id.equal,
        whereArgs: [orphanStrengthId],
      );

      final orphanCardioId = await db.insert(
        Exercise.table,
        Exercise.create(
          name: 'Orphan Cardio',
          type: ExerciseType.cardio,
        ).toMap(),
      );

      final singleCardio = await service.getExercise(orphanCardioId);
      expect(singleCardio.isErr(), isTrue);
      expect(singleCardio.error.type, SingleErrorTypes.operationFailure);
    },
  );

  test('createExercise rolls back parent row when subtype insert is ignored', () async {
    final db = await testDatabase.db;
    await db.execute('''
        CREATE TRIGGER test_ignore_strength_insert
        BEFORE INSERT ON ${StrengthExercise.table}
        BEGIN
          SELECT RAISE(IGNORE);
        END;
      ''');
    await db.execute('''
        CREATE TRIGGER test_ignore_cardio_insert
        BEFORE INSERT ON ${CardioExercise.table}
        BEGIN
          SELECT RAISE(IGNORE);
        END;
      ''');
    addTearDown(() async {
      await db.execute('DROP TRIGGER IF EXISTS test_ignore_strength_insert');
      await db.execute('DROP TRIGGER IF EXISTS test_ignore_cardio_insert');
    });

    final strengthResult = await service.createExercise(
      const ExerciseInput(
        name: 'Blocked Strength',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ),
    );
    expect(strengthResult.isErr(), isTrue);
    expect(strengthResult.error.type, SingleErrorTypes.operationFailure);

    final cardioResult = await service.createExercise(
      const ExerciseInput(
        name: 'Blocked Cardio',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      ),
    );
    expect(cardioResult.isErr(), isTrue);
    expect(cardioResult.error.type, SingleErrorTypes.operationFailure);

    expect(await db.query(Exercise.table), isEmpty);

    // Allow strength inserts while blocking cardio inserts to verify a partial
    // batch in createExercises rolls back earlier rows cleanly.
    await db.execute('DROP TRIGGER IF EXISTS test_ignore_strength_insert');
    final batchResult = await service.createExercises(const [
      ExerciseInput(
        name: 'Allowed Strength',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ),
      ExerciseInput(
        name: 'Blocked Batch Cardio',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      ),
    ]);
    expect(batchResult.isErr(), isTrue);
    expect(batchResult.error.type, OperationErrorTypes.operationFailure);
    expect(await db.query(Exercise.table), isEmpty);
    expect(await db.query(StrengthExercise.table), isEmpty);
    expect(await db.query(CardioExercise.table), isEmpty);
  });

  test('createExercises rejects missing equipment IDs with invalidInput before inserting rows', () async {
    final db = await testDatabase.db;
    final existingEquipmentId = await db.insert(
      Equipment.table,
      Equipment.create(name: 'Kettlebell').toMap(),
    );

    final result = await service.createExercises([
      ExerciseInput(
        name: 'Kettlebell Swing',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.legs,
          muscles: TargetMuscles(primary: {Muscle.glutes}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {existingEquipmentId, 999999},
      ),
    ]);

    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.invalidInput);
    expect(await db.query(Exercise.table), isEmpty);
    expect(await db.query(StrengthExercise.table), isEmpty);
  });

  test(
    'rejects contradictory type and subtype filters with invalidInput',
    () async {
      final cardioWithMuscleGroup = await service.getExercises(
        type: ExerciseType.cardio,
        muscleGroup: MuscleGroup.push,
      );
      expect(cardioWithMuscleGroup.isErr(), isTrue);
      expect(
        cardioWithMuscleGroup.error.type,
        OperationErrorTypes.invalidInput,
      );

      final strengthWithCardioMode = await service.getExercises(
        type: ExerciseType.strength,
        cardioBaseMode: CardioBaseMode.time,
      );
      expect(strengthWithCardioMode.isErr(), isTrue);
      expect(
        strengthWithCardioMode.error.type,
        OperationErrorTypes.invalidInput,
      );

      final strengthWithCardioUnitType = await service.getAllExercises(
        type: ExerciseType.strength,
        cardioUnitType: CardioUnitType.distance,
      );
      expect(strengthWithCardioUnitType.isErr(), isTrue);
      expect(
        strengthWithCardioUnitType.error.type,
        OperationErrorTypes.invalidInput,
      );

      final mixedSubtypesWithoutType = await service.getAllExercises(
        muscleGroup: MuscleGroup.pull,
        cardioBaseMode: CardioBaseMode.units,
      );
      expect(mixedSubtypesWithoutType.isErr(), isTrue);
      expect(
        mixedSubtypesWithoutType.error.type,
        OperationErrorTypes.invalidInput,
      );
    },
  );

  test('locks cardio exercise unitType and unit when a standalone cardio exercise record exists', () async {
    final created = await service.createExercise(
      const ExerciseInput(
        name: 'Standalone Locked Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      ),
    );
    expect(created.isOk(), isTrue);
    final exerciseId = created.value.id;
    expect(created.value.isCardioUnitLocked, isFalse);

    final recordRepo = ExerciseRecordRepository.create();
    final recordResult = await recordRepo.createExerciseRecord(
      ExerciseRecordInput(
        exerciseId: exerciseId,
        details: const CardioExerciseRecordDetails(
          mode: CardioBaseMode.units,
          quantity: 5,
          durationSecs: 1500,
        ),
        recordDate: DateTime(2026, 11, 1),
      ),
    );
    expect(recordResult.isOk(), isTrue);

    final fetched = await service.getExercise(exerciseId);
    expect(fetched.isOk(), isTrue);
    expect(fetched.value.isCardioUnitLocked, isTrue);

    final unitChange = await service.updateExercise(
      exerciseId,
      const ExerciseInput(
        name: 'Standalone Locked Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'mi',
        ),
      ),
    );
    expect(unitChange.isErr(), isTrue);
    expect(unitChange.error.type, SingleErrorTypes.invalidInput);
    expect(unitChange.error.description, contains('exercise records'));

    final modeOnlyChange = await service.updateExercise(
      exerciseId,
      const ExerciseInput(
        name: 'Standalone Locked Run',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      ),
    );
    expect(modeOnlyChange.isOk(), isTrue);
    expect(
      modeOnlyChange.value.getDetails<CardioExerciseDetails>()?.defaultMode,
      CardioBaseMode.time,
    );

    final deleteRecord = await recordRepo.deleteExerciseRecord(
      recordResult.value.id,
    );
    expect(deleteRecord.isOk(), isTrue);

    final unlocked = await service.getExercise(exerciseId);
    expect(unlocked.isOk(), isTrue);
    expect(unlocked.value.isCardioUnitLocked, isFalse);
  });
}
