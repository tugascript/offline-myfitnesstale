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

import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/max_strength_calculator.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  const emptyMuscles = TargetMuscles(primary: {}, secondary: {});

  Future<int> insertStrengthExercise(Database db, String name) {
    return db.insert(
      Exercise.table,
      Exercise.create(
        name: name,
        description: 'Strength exercise',
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: emptyMuscles,
          weightProgress: ExerciseWeightProgress.positive,
        ),
      ).toMap(),
    );
  }

  Future<int> insertCardioExercise(
    Database db,
    String name, {
    CardioBaseMode defaultMode = CardioBaseMode.time,
    CardioUnitType unitType = CardioUnitType.distance,
    String unit = 'meters',
  }) {
    return db.insert(
      Exercise.table,
      Exercise.create(
        name: name,
        description: 'Cardio exercise',
        details: CardioExerciseDetails(
          defaultMode: defaultMode,
          unitType: unitType,
          unit: unit,
        ),
      ).toMap(),
    );
  }

  group('ExerciseRecordDetails and ExerciseRecord serialization', () {
    test(
      'StrengthExerciseRecordDetails serializes, copies, and computes 1RM',
      () {
        final created = StrengthExerciseRecordDetails.create(
          weight: 100000,
          reps: 5,
        );
        expect(created.type, ExerciseType.strength);
        expect(
          created.maxStrength,
          MaxStrengthCalculator.calculateMaxStrength(5, 100000),
        );

        final roundTripped = ExerciseRecordDetails.fromJson(
          ExerciseType.strength,
          created.toJson(),
        );
        expect(roundTripped, created);

        final fromMap = ExerciseRecordDetails.fromMap(
          ExerciseType.strength,
          created.toMap(),
        );
        expect(fromMap, created);

        final updated = created.copyWith(weight: 120000, reps: 3);
        expect(updated.weight, 120000);
        expect(updated.reps, 3);
        expect(
          updated.maxStrength,
          MaxStrengthCalculator.calculateMaxStrength(3, 120000),
        );
      },
    );

    test(
      'CardioExerciseRecordDetails serializes and copies without rep max',
      () {
        const details = CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 5000,
          durationSecs: 1800,
          rpe: 8,
        );
        expect(details.type, ExerciseType.cardio);
        expect(details.toMap(), {
          'mode': 'time',
          'quantity': 5000,
          'durationSecs': 1800,
          'rpe': 8,
        });

        final roundTripped = ExerciseRecordDetails.fromJson(
          ExerciseType.cardio,
          details.toJson(),
        );
        expect(roundTripped, details);

        final fromMap = ExerciseRecordDetails.fromMap(
          ExerciseType.cardio,
          details.toMap(),
        );
        expect(fromMap, details);

        final updated = details.copyWith(
          mode: CardioBaseMode.units,
          quantity: 10000,
          durationSecs: 3600,
          rpe: 9,
        );
        expect(updated.mode, CardioBaseMode.units);
        expect(updated.quantity, 10000);
        expect(updated.durationSecs, 3600);
        expect(updated.rpe, 9);
      },
    );

    test('ExerciseRecord round-trips both strength and cardio rows and supports Nullable copyWith', () {
      const pic = PictureData(
        uri: 'file:///run.jpg',
        storage: PictureStorage.files,
      );
      const vid = VideoData(
        uri: 'https://youtu.be/run',
        platform: VideoPlatform.youtube,
      );
      const cardioDetails = CardioExerciseRecordDetails(
        mode: CardioBaseMode.time,
        quantity: 12000,
        durationSecs: 3600,
        rpe: 7,
      );

      final cardioModel = ExerciseRecord.create(
        exerciseId: 42,
        details: cardioDetails,
        recordDate: 1700000000,
        picture: pic,
        video: vid,
      ).copyWith(id: const Nullable(7));

      expect(cardioModel.type, ExerciseType.cardio);
      expect(ExerciseRecord.fromMap(cardioModel.toMap()), cardioModel);

      final cleared = cardioModel.copyWith(
        picture: const Nullable(null),
        video: const Nullable(null),
      );
      expect(cleared.picture, isNull);
      expect(cleared.video, isNull);
      expect(cleared.details, cardioDetails);

      final cardioDto = ExerciseRecordDto.fromModel(cardioModel);
      expect(cardioDto.type, ExerciseType.cardio);
      expect(
        cardioDto.getDetails<CardioExerciseRecordDetails>(),
        cardioDetails,
      );
      expect(cardioDto.getDetails<StrengthExerciseRecordDetails>(), isNull);

      final emptyCardio = ExerciseRecordDto.empty(type: ExerciseType.cardio);
      expect(emptyCardio.type, ExerciseType.cardio);
      expect(emptyCardio.getDetails<CardioExerciseRecordDetails>(), isNotNull);

      final emptyStrength = ExerciseRecordDto.empty();
      expect(emptyStrength.type, ExerciseType.strength);
      expect(
        emptyStrength.getDetails<StrengthExerciseRecordDetails>(),
        isNotNull,
      );
    });
  });

  group('ExerciseRecordRepository cardio support', () {
    setUp(() async {
      await testDatabase.initialize();
    });

    tearDown(() async {
      await testDatabase.destroy();
    });

    test(
      'supports full cardio CRUD and PUT nullable clearing of media',
      () async {
        final db = await testDatabase.db;
        final runId = await insertCardioExercise(db, 'Outdoor Run');
        final repo = ExerciseRecordRepository.create();

        const pic = PictureData(
          uri: 'file:///run.jpg',
          storage: PictureStorage.files,
        );
        const vid = VideoData(
          uri: 'https://youtu.be/cardio',
          platform: VideoPlatform.youtube,
        );

        final created = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.time,
              quantity: 5000,
              durationSecs: 1500,
              rpe: 8,
            ),
            recordDate: DateTime.utc(2026, 9, 10),
            picture: const Nullable(pic),
            video: const Nullable(vid),
          ),
        );
        expect(created.isOk(), isTrue);
        expect(created.value.type, ExerciseType.cardio);
        expect(created.value.exercise?.name, 'Outdoor Run');
        expect(
          created.value.getDetails<CardioExerciseRecordDetails>(),
          const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5000,
            durationSecs: 1500,
            rpe: 8,
          ),
        );
        expect(created.value.picture?.uri, pic.uri);
        expect(created.value.picture?.storage, pic.storage);
        expect(created.value.video?.uri, vid.uri);
        expect(created.value.video?.platform, vid.platform);

        final fetched = await repo.getExerciseRecord(created.value.id);
        expect(fetched.isOk(), isTrue);
        expect(fetched.value, created.value);

        final updated = await repo.updateExerciseRecord(
          created.value.id,
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 10000,
              durationSecs: 3200,
              rpe: 9,
            ),
            recordDate: DateTime.utc(2026, 9, 11),
          ),
        );
        expect(updated.isOk(), isTrue);
        expect(
          updated.value.getDetails<CardioExerciseRecordDetails>(),
          const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 10000,
            durationSecs: 3200,
            rpe: 9,
          ),
        );
        expect(updated.value.picture, isNull);
        expect(updated.value.video, isNull);

        final deleted = await repo.deleteExerciseRecord(created.value.id);
        expect(deleted.isOk(), isTrue);
        final missing = await repo.getExerciseRecord(created.value.id);
        expect(missing.isErr(), isTrue);
        expect(missing.error.type, SingleErrorTypes.notFound);
      },
    );

    test('validates cardio durationSecs (1..18000), quantity (>0), rpe (1..10), and strength bounds', () async {
      final db = await testDatabase.db;
      final bikeId = await insertCardioExercise(db, 'Cycling');
      final pressId = await insertStrengthExercise(db, 'Overhead Press');
      final repo = ExerciseRecordRepository.create();

      // Exact cardio min/max boundaries pass
      final minBound = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 1,
            durationSecs: kMinCardioRecordDurationSecs,
            rpe: 1,
          ),
          recordDate: DateTime.utc(2026, 9, 1),
        ),
      );
      expect(minBound.isOk(), isTrue);

      final maxBound = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 150000,
            durationSecs: kMaxCardioRecordDurationSecs,
            rpe: 10,
          ),
          recordDate: DateTime.utc(2026, 9, 2),
        ),
      );
      expect(maxBound.isOk(), isTrue);

      // Invalid cardio boundaries fail with invalidInput
      final invalidCardioCases = <CardioExerciseRecordDetails>[
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 100,
          durationSecs: 0,
          rpe: 5,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 100,
          durationSecs: -60,
          rpe: 5,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 100,
          durationSecs: kMaxCardioRecordDurationSecs + 1,
          rpe: 5,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 0,
          durationSecs: 600,
          rpe: 5,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: -10,
          durationSecs: 600,
          rpe: 5,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 100,
          durationSecs: 600,
          rpe: 0,
        ),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 100,
          durationSecs: 600,
          rpe: 11,
        ),
      ];
      for (final details in invalidCardioCases) {
        final res = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: bikeId,
            details: details,
            recordDate: DateTime.utc(2026, 9, 3),
          ),
        );
        expect(res.isErr(), isTrue, reason: 'Expected error for $details');
        expect(res.error.type, SingleErrorTypes.invalidInput);
      }

      // Strength validation & authoritative maxStrength normalization
      final negativeWeight = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: pressId,
          details: const StrengthExerciseRecordDetails(
            weight: -1,
            reps: 5,
            maxStrength: 0,
          ),
          recordDate: DateTime.utc(2026, 9, 4),
        ),
      );
      expect(negativeWeight.isErr(), isTrue);
      expect(negativeWeight.error.type, SingleErrorTypes.invalidInput);

      final zeroReps = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: pressId,
          details: const StrengthExerciseRecordDetails(
            weight: 60000,
            reps: 0,
            maxStrength: 0,
          ),
          recordDate: DateTime.utc(2026, 9, 4),
        ),
      );
      expect(zeroReps.isErr(), isTrue);
      expect(zeroReps.error.type, SingleErrorTypes.invalidInput);

      final bodyweightAndNormalized = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: pressId,
          details: const StrengthExerciseRecordDetails(
            weight: 80000,
            reps: 5,
            maxStrength: 9999999,
          ),
          recordDate: DateTime.utc(2026, 9, 5),
        ),
      );
      expect(bodyweightAndNormalized.isOk(), isTrue);
      expect(
        bodyweightAndNormalized.value
            .getDetails<StrengthExerciseRecordDetails>()
            ?.maxStrength,
        MaxStrengthCalculator.calculateMaxStrength(5, 80000),
      );
    });

    test(
      'rejects type mismatches on create, update, and strength goals',
      () async {
        final db = await testDatabase.db;
        final runId = await insertCardioExercise(db, 'Track Run');
        final benchId = await insertStrengthExercise(db, 'Bench Press');
        final repo = ExerciseRecordRepository.create();

        // Cardio details for strength exercise -> invalidInput
        final cardioOnStrength = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: benchId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.time,
              quantity: 5000,
              durationSecs: 1500,
              rpe: 7,
            ),
            recordDate: DateTime.utc(2026, 9, 10),
          ),
        );
        expect(cardioOnStrength.isErr(), isTrue);
        expect(cardioOnStrength.error.type, SingleErrorTypes.invalidInput);

        // Strength details for cardio exercise -> invalidInput
        final strengthOnCardio = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: StrengthExerciseRecordDetails.create(
              weight: 80000,
              reps: 5,
            ),
            recordDate: DateTime.utc(2026, 9, 10),
          ),
        );
        expect(strengthOnCardio.isErr(), isTrue);
        expect(strengthOnCardio.error.type, SingleErrorTypes.invalidInput);

        // Create valid cardio record then try to update it into a strength exercise -> invalidInput
        final cardioRecord = (await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.time,
              quantity: 4000,
              durationSecs: 1200,
              rpe: 7,
            ),
            recordDate: DateTime.utc(2026, 9, 10),
          ),
        )).value;

        final crossTypeUpdate = await repo.updateExerciseRecord(
          cardioRecord.id,
          ExerciseRecordInput(
            exerciseId: benchId,
            details: StrengthExerciseRecordDetails.create(
              weight: 80000,
              reps: 5,
            ),
            recordDate: DateTime.utc(2026, 9, 11),
          ),
        );
        expect(crossTypeUpdate.isErr(), isTrue);
        expect(crossTypeUpdate.error.type, SingleErrorTypes.invalidInput);

        // Strength goals reject cardio exercises on create and update
        final cardioGoalCreate = await repo.createStrengthGoal(
          StrengthGoalInput(
            exerciseId: runId,
            targetWeight: 100000,
            targetReps: 5,
            targetMaxStrength: 116667,
            startDate: DateTime.utc(2026, 9, 1),
          ),
        );
        expect(cardioGoalCreate.isErr(), isTrue);
        expect(cardioGoalCreate.error.type, SingleErrorTypes.invalidInput);

        final validGoal = (await repo.createStrengthGoal(
          StrengthGoalInput(
            exerciseId: benchId,
            targetWeight: 100000,
            targetReps: 5,
            targetMaxStrength: 116667,
            startDate: DateTime.utc(2026, 9, 1),
          ),
        )).value;

        final cardioGoalUpdate = await repo.updateStrengthGoal(
          validGoal.id,
          StrengthGoalInput(
            exerciseId: runId,
            targetWeight: 100000,
            targetReps: 5,
            targetMaxStrength: 116667,
            startDate: DateTime.utc(2026, 9, 1),
          ),
        );
        expect(cardioGoalUpdate.isErr(), isTrue);
        expect(cardioGoalUpdate.error.type, SingleErrorTypes.invalidInput);
      },
    );

    test('filters getExerciseRecords and getLatestRecord by ExerciseType without affecting strength goals', () async {
      final db = await testDatabase.db;
      final benchId = await insertStrengthExercise(db, 'Bench Press');
      final runId = await insertCardioExercise(db, '5K Run');
      final rowId = await insertCardioExercise(
        db,
        'Rowing',
        unitType: CardioUnitType.action,
        unit: 'strokes',
      );
      final repo = ExerciseRecordRepository.create();

      final openGoalId = await db.insert(
        StrengthGoal.table,
        StrengthGoal.create(
          exerciseId: benchId,
          targetWeight: 100000,
          targetReps: 5,
          targetMaxStrength: 116667,
          startDate: DateUtilities.getDateUnix(DateTime.utc(2026, 8, 1)),
        ).toMap(),
      );

      final strengthRecord = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(weight: 90000, reps: 5),
          recordDate: DateTime.utc(2026, 9, 1),
        ),
      )).value;
      final olderCardio = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5000,
            durationSecs: 1400,
            rpe: 8,
          ),
          recordDate: DateTime.utc(2026, 9, 5),
        ),
      )).value;
      final latestCardio = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: rowId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 850,
            durationSecs: 1800,
            rpe: 9,
          ),
          recordDate: DateTime.utc(2026, 9, 10),
        ),
      )).value;

      // Strength goal remains untouched by cardio creations
      expect(
        (await repo.getStrengthGoal(openGoalId)).value.status,
        ProgressStatus.inProgress,
      );

      // Unfiltered records returns all 3 with exercise DTO attached
      final allRecords = await repo.getExerciseRecords();
      expect(allRecords.isOk(), isTrue);
      expect(allRecords.value.total, 3);
      expect(allRecords.value.data.map((r) => r.id).toList(), [
        latestCardio.id,
        olderCardio.id,
        strengthRecord.id,
      ]);
      expect(allRecords.value.data.every((r) => r.exercise != null), isTrue);

      // Cardio-filtered records returns only the 2 cardio records
      final cardioRecords = await repo.getExerciseRecords(
        type: ExerciseType.cardio,
      );
      expect(cardioRecords.isOk(), isTrue);
      expect(cardioRecords.value.total, 2);
      expect(cardioRecords.value.data.map((r) => r.id).toList(), [
        latestCardio.id,
        olderCardio.id,
      ]);

      // Strength-filtered records returns only the 1 strength record
      final strengthRecords = await repo.getExerciseRecords(
        type: ExerciseType.strength,
      );
      expect(strengthRecords.isOk(), isTrue);
      expect(strengthRecords.value.total, 1);
      expect(strengthRecords.value.data.single.id, strengthRecord.id);

      // Scoped by exerciseId + dateRange omits exercise DTO
      final scopedCardio = await repo.getExerciseRecords(
        exerciseId: runId,
        type: ExerciseType.cardio,
        dateRange: (DateTime.utc(2026, 9, 1), DateTime.utc(2026, 9, 6)),
      );
      expect(scopedCardio.isOk(), isTrue);
      expect(scopedCardio.value.total, 1);
      expect(scopedCardio.value.data.single.id, olderCardio.id);
      expect(scopedCardio.value.data.single.exercise, isNull);

      // Latest record by type
      final globalLatest = await repo.getLatestRecord();
      expect(globalLatest.isOk(), isTrue);
      expect(globalLatest.value.id, latestCardio.id);
      expect(globalLatest.value.exercise?.name, 'Rowing');

      final strengthLatest = await repo.getLatestRecord(
        null,
        ExerciseType.strength,
      );
      expect(strengthLatest.isOk(), isTrue);
      expect(strengthLatest.value.id, strengthRecord.id);
      expect(strengthLatest.value.exercise?.name, 'Bench Press');

      final cardioLatest = await repo.getLatestRecord(
        null,
        ExerciseType.cardio,
      );
      expect(cardioLatest.isOk(), isTrue);
      expect(cardioLatest.value.id, latestCardio.id);

      final runLatest = await repo.getLatestRecord(runId, ExerciseType.cardio);
      expect(runLatest.isOk(), isTrue);
      expect(runLatest.value.id, olderCardio.id);
      expect(runLatest.value.exercise, isNull);
    });
  });

  group('ExerciseRecordCubit cardio support', () {
    setUp(() async {
      await testDatabase.initialize();
    });

    tearDown(() async {
      await testDatabase.destroy();
    });

    test('creates, updates, deletes cardio records with type-scoped refresh and without touching strength goals', () async {
      final db = await testDatabase.db;
      final benchId = await insertStrengthExercise(db, 'Bench Press');
      final runId = await insertCardioExercise(db, 'Outdoor Run');
      final repo = ExerciseRecordRepository.create();
      final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(cubit.close);

      // Seed an open strength goal & a strength record
      await cubit.createStrengthGoal(
        StrengthGoalInput(
          exerciseId: benchId,
          targetWeight: 100000,
          targetReps: 5,
          targetMaxStrength: 116667,
          startDate: DateTime.utc(2026, 8, 1),
        ),
      );
      final initialActiveGoal = cubit.state.activeStrengthGoal;
      expect(initialActiveGoal, isNotNull);

      await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(weight: 90000, reps: 5),
          recordDate: DateTime.utc(2026, 9, 20),
        ),
      );

      // Scope cubit to strength-only list and strength-only latest
      await cubit.getExerciseRecords(type: ExerciseType.strength, offset: 0);
      await cubit.getLatestExerciseRecord(null, ExerciseType.strength);
      expect(cubit.state.recordPagination.type, ExerciseType.strength);
      expect(cubit.state.latestExerciseType, ExerciseType.strength);
      expect(cubit.state.exerciseRecords, hasLength(1));
      expect(cubit.state.latestExerciseRecord?.exerciseId, benchId);

      // Creating a newer cardio record must NOT overwrite strength-filtered list or latest
      final createdOk = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5000,
            durationSecs: 1450,
            rpe: 8,
          ),
          recordDate: DateTime.utc(2026, 9, 25),
        ),
      );
      expect(createdOk, isTrue);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.selectedExerciseRecord?.type, ExerciseType.cardio);
      expect(cubit.state.recordPagination.type, ExerciseType.strength);
      expect(cubit.state.exerciseRecords, hasLength(1));
      expect(cubit.state.exerciseRecords.single.exerciseId, benchId);
      expect(cubit.state.latestExerciseRecord?.exerciseId, benchId);
      expect(cubit.state.activeStrengthGoal, initialActiveGoal);

      final firstCardioId = cubit.state.selectedExerciseRecord!.id;

      // Switch cubit to cardio-only scope
      await cubit.getExerciseRecords(type: ExerciseType.cardio, offset: 0);
      await cubit.getLatestExerciseRecord(null, ExerciseType.cardio);
      expect(cubit.state.recordPagination.type, ExerciseType.cardio);
      expect(cubit.state.latestExerciseType, ExerciseType.cardio);
      expect(cubit.state.exerciseRecords.map((r) => r.id).toList(), [
        firstCardioId,
      ]);
      expect(cubit.state.latestExerciseRecord?.id, firstCardioId);

      // Create an older cardio record and verify cardio list & latest stay accurate
      final secondOk = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 4500,
            durationSecs: 1500,
            rpe: 7,
          ),
          recordDate: DateTime.utc(2026, 9, 10),
        ),
      );
      expect(secondOk, isTrue);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.exerciseRecords, hasLength(2));
      expect(cubit.state.latestExerciseRecord?.id, firstCardioId);
      final olderCardioId = cubit.state.selectedExerciseRecord!.id;

      // Update the latest cardio record
      final updateOk = await cubit.updateExerciseRecord(
        firstCardioId,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5200,
            durationSecs: 1450,
            rpe: 9,
          ),
          recordDate: DateTime.utc(2026, 9, 25),
        ),
      );
      expect(updateOk, isTrue);
      expect(cubit.state.isLoading, isFalse);
      expect(
        cubit.state.latestExerciseRecord
            ?.getDetails<CardioExerciseRecordDetails>()
            ?.quantity,
        5200,
      );

      // Delete the latest cardio record: latest must fall back to the older cardio record (2026-09-10),
      // NOT the newer strength record (2026-09-20), because latestExerciseType is ExerciseType.cardio.
      await cubit.deleteExerciseRecord(firstCardioId);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.exerciseRecords.map((r) => r.id).toList(), [
        olderCardioId,
      ]);
      expect(cubit.state.recordPagination.total, 1);
      expect(cubit.state.latestExerciseRecord?.id, olderCardioId);
      expect(cubit.state.latestExerciseRecord?.type, ExerciseType.cardio);
    });

    test('surfaces validation error description when creating invalid cardio record', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, 'Sprint');
      final cubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      final ok = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 1000,
            durationSecs: kMaxCardioRecordDurationSecs + 1,
            rpe: 8,
          ),
          recordDate: DateTime.utc(2026, 9, 25),
        ),
      );

      expect(ok, isFalse);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.error?.type, SingleErrorTypes.invalidInput.name);
      expect(cubit.state.error?.description, contains('5 hours'));
    });

    test('create and update fall back to recordPagination scope for latest refresh when getLatestExerciseRecord was never called', () async {
      final db = await testDatabase.db;
      final benchId = await insertStrengthExercise(db, 'Bench Press');
      final runId = await insertCardioExercise(db, 'Tempo Run');
      final repo = ExerciseRecordRepository.create();

      // Seed a newer strength record directly in the DB
      final newerStrength = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(
            weight: 100000,
            reps: 5,
          ),
          recordDate: DateTime.utc(2026, 9, 25),
        ),
      )).value;
      expect(newerStrength.type, ExerciseType.strength);

      final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(cubit.close);

      // Only scope the list to cardio; never call getLatestExerciseRecord
      await cubit.getExerciseRecords(type: ExerciseType.cardio, offset: 0);
      expect(cubit.state.latestRequestId, 0);
      expect(cubit.state.latestExerciseType, isNull);
      expect(cubit.state.recordPagination.type, ExerciseType.cardio);

      // Creating an older cardio record must refresh latest using cardio scope,
      // NOT pull in the newer strength record.
      final createdOk = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5000,
            durationSecs: 1500,
            rpe: 8,
          ),
          recordDate: DateTime.utc(2026, 9, 10),
        ),
      );
      expect(createdOk, isTrue);
      final cardioId = cubit.state.selectedExerciseRecord!.id;
      expect(cubit.state.latestExerciseRecord?.id, cardioId);
      expect(cubit.state.latestExerciseRecord?.type, ExerciseType.cardio);

      // Updating the cardio record must likewise preserve cardio scope for latest
      final updatedOk = await cubit.updateExerciseRecord(
        cardioId,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5500,
            durationSecs: 1500,
            rpe: 9,
          ),
          recordDate: DateTime.utc(2026, 9, 10),
        ),
      );
      expect(updatedOk, isTrue);
      expect(cubit.state.latestExerciseRecord?.id, cardioId);
      expect(
        cubit.state.latestExerciseRecord
            ?.getDetails<CardioExerciseRecordDetails>()
            ?.quantity,
        5500,
      );

      // Creating a strength record while cardio-list-scoped must not replace latest
      final strengthOk = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(
            weight: 105000,
            reps: 5,
          ),
          recordDate: DateTime.utc(2026, 9, 28),
        ),
      );
      expect(strengthOk, isTrue);
      expect(cubit.state.latestExerciseRecord?.id, cardioId);
      expect(cubit.state.latestExerciseRecord?.type, ExerciseType.cardio);

      // Deleting the only cardio record while latestRequestId == 0 must keep cardio
      // scope (clearing latest to null instead of pulling in the newer strength record)
      await cubit.deleteExerciseRecord(cardioId);
      expect(cubit.state.latestRequestId, 0);
      expect(cubit.state.latestExerciseRecord, isNull);
    });
  });
}
