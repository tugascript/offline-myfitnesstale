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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  late TestDatabase testDb;
  late ExerciseRepository exerciseRepository;
  late ExerciseRecordRepository recordRepository;

  setUp(() async {
    testDb = TestDatabase();
    await testDb.initialize();
    final helper = DatabaseHelper();
    exerciseRepository = ExerciseRepository.create(helper);
    recordRepository = ExerciseRecordRepository.create(helper);
  });

  tearDown(() async {
    await testDb.destroy();
  });

  Future<int> createCardioExercise(String name) async {
    final result = await exerciseRepository.createExercise(
      ExerciseInput(
        name: name,
        description: const Nullable('Cardio'),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        difficulty: const Nullable(Difficulty.beginner),
      ),
    );
    expect(result.isOk(), isTrue);
    return result.value.id;
  }

  test(
    'CardioExerciseRecord model toMap/fromMap/toJson/fromJson round-trip',
    () {
      final model = CardioExerciseRecord(
        id: 7,
        exerciseId: 42,
        mode: CardioBaseMode.units,
        quantity: 5000,
        durationSecs: 1500,
        rpe: 8,
        recordDate: 1735689600,
        createdAt: 1735689600,
        updatedAt: 1735689600,
      );

      expect(CardioExerciseRecord.fromMap(model.toMap()), model);
      expect(CardioExerciseRecord.fromJson(model.toJson()), model);
      expect(model.copyWith(rpe: const Nullable<int>(null)).rpe, isNull);
    },
  );

  test('unit lock triggers from standalone cardio_exercise_records alone (zero goals)', () async {
    final exId = await createCardioExercise('Standalone Lock Run');
    final rec = await recordRepository.createCardioExerciseRecord(
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.units,
        quantity: 3000,
        durationSecs: 900,
        recordDate: DateTime(2026, 12, 20),
      ),
    );
    expect(rec.isOk(), isTrue);

    final updateUnit = await exerciseRepository.updateExercise(
      exId,
      const ExerciseInput(
        name: 'Standalone Lock Run',
        description: Nullable('Cardio'),
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
        difficulty: Nullable(Difficulty.beginner),
      ),
    );
    expect(updateUnit.isErr(), isTrue);
    expect(updateUnit.error.description, contains('cardio records'));
  });

  test('rejects incompatible mode completing time goal and supports update-triggered completion', () async {
    final exId = await createCardioExercise('Mode Match Run');

    final timeGoal = await recordRepository.createCardioGoal(
      CardioGoalInput(
        exerciseId: exId,
        name: const Nullable('Run 30 minutes'),
        mode: CardioBaseMode.time,
        targetQuantity: 0,
        targetDurationSecs: 1800,
        startDate: DateTime(2026, 12, 10),
      ),
    );
    expect(timeGoal.isOk(), isTrue);

    // Units-mode record with optional duration 2400s must NOT complete time-mode goal.
    final unitsRec = await recordRepository.createCardioExerciseRecord(
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.units,
        quantity: 5000,
        durationSecs: 2400,
        recordDate: DateTime(2026, 12, 20),
      ),
    );
    expect(unitsRec.isOk(), isTrue);
    expect(
      (await recordRepository.getActiveCardioGoal(exerciseId: exId)).isOk(),
      isTrue,
    );

    // Short time-mode record must NOT complete goal.
    final shortTime = await recordRepository.createCardioExerciseRecord(
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.time,
        quantity: 2000,
        durationSecs: 1200,
        recordDate: DateTime(2026, 12, 20),
      ),
    );
    expect(shortTime.isOk(), isTrue);
    expect(
      (await recordRepository.getActiveCardioGoal(exerciseId: exId)).isOk(),
      isTrue,
    );

    // Updating the time-mode record to meet target MUST complete the goal.
    final updated = await recordRepository.updateCardioExerciseRecord(
      shortTime.value.id,
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.time,
        quantity: 5500,
        durationSecs: 1900,
        rpe: const Nullable(null),
        recordDate: DateTime(2026, 12, 20),
      ),
    );
    expect(updated.isOk(), isTrue);
    expect(updated.value.rpe, isNull);
    final activeAfter = await recordRepository.getActiveCardioGoal(
      exerciseId: exId,
    );
    expect(activeAfter.isErr(), isTrue);
    expect(activeAfter.error.type, SingleErrorTypes.notFound);
  });

  test('validation, pagination offset, dateRange filter, latest, and cascade delete', () async {
    final exId = await createCardioExercise('Pagination Run');

    final invalidRpe = await recordRepository.createCardioExerciseRecord(
      CardioExerciseRecordInput(
        exerciseId: exId,
        mode: CardioBaseMode.units,
        quantity: 1000,
        durationSecs: 300,
        rpe: const Nullable(11),
        recordDate: DateTime(2026, 12, 20),
      ),
    );
    expect(invalidRpe.isErr(), isTrue);
    expect(invalidRpe.error.type, SingleErrorTypes.invalidInput);

    final dates = [
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 20),
    ];
    for (var i = 0; i < dates.length; i++) {
      final res = await recordRepository.createCardioExerciseRecord(
        CardioExerciseRecordInput(
          exerciseId: exId,
          mode: CardioBaseMode.units,
          quantity: 1000 * (i + 1),
          durationSecs: 300 * (i + 1),
          recordDate: dates[i],
        ),
      );
      expect(res.isOk(), isTrue);
    }

    final page2 = await recordRepository.getCardioExerciseRecords(
      exerciseId: exId,
      pagination: const PageRequest(limit: 1, offset: 1),
    );
    expect(page2.isOk(), isTrue);
    expect(page2.value.total, 3);
    expect(page2.value.data.single.quantity, 2000);

    final filtered = await recordRepository.getCardioExerciseRecords(
      exerciseId: exId,
      dateRange: (DateTime(2026, 12, 5), DateTime(2026, 12, 15)),
    );
    expect(filtered.isOk(), isTrue);
    expect(filtered.value.total, 1);
    expect(filtered.value.data.single.quantity, 2000);

    final latest = await recordRepository.getLatestCardioExerciseRecord(
      exerciseId: exId,
    );
    expect(latest.isOk(), isTrue);
    expect(latest.value?.quantity, 3000);

    // ON DELETE CASCADE removes standalone records when exercise is deleted.
    final delEx = await exerciseRepository.deleteExercise(exId);
    expect(delEx.isOk(), isTrue);
    final db = await DatabaseHelper().db;
    final remaining = await db.query(
      CardioExerciseRecord.table,
      where: '${CardioExerciseRecordColumns.exerciseId.value} = ?',
      whereArgs: [exId],
    );
    expect(remaining, isEmpty);
  });
}
