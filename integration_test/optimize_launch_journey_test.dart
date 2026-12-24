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

import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_db_snapshot_reader.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/routing/routes.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/records/exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/weight_record_card.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

Future<({int cardioId, int strengthId})> _seedHistoryScaleData(
  Database db,
) async {
  final now = DateTime.now();
  final nowUnix = DateUtilities.getDateUnix(now);

  // Pick one seeded strength exercise.
  final strengthRows = await db.query(
    Exercise.table,
    where: '${ExerciseColumns.type.value} = ?',
    whereArgs: [ExerciseType.strength.value],
    limit: 1,
  );
  final strengthId = strengthRows.first['id']! as int;

  // Insert a dedicated cardio exercise.
  final cardioId = await db.insert(
    Exercise.table,
    Exercise(
      name: 'Optimize Launch Run',
      description: 'E2E cardio scale test',
      type: ExerciseType.cardio,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  await db.insert(
    CardioExercise.table,
    CardioExercise(
      exerciseId: cardioId,
      defaultMode: CardioBaseMode.units,
      unitType: CardioUnitType.distance,
      unit: 'm',
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );

  // Seed 519 recent cardio records (within 90 days) + 1 historical (2024).
  final cardioBatch = db.batch();
  for (var i = 0; i < 519; i++) {
    final d = now.subtract(Duration(minutes: i * 120));
    final u = DateUtilities.getDateUnix(d);
    cardioBatch.insert(
      CardioExerciseRecord.table,
      CardioExerciseRecord(
        exerciseId: cardioId,
        mode: CardioBaseMode.units,
        quantity: 5000 + (i % 10) * 100,
        durationSecs: 1500 + (i % 10) * 30,
        rpe: (i % 10) + 1,
        recordDate: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
  }
  final oldUnix = DateUtilities.getDateUnix(DateTime(2024, 6, 15, 9));
  cardioBatch.insert(
    CardioExerciseRecord.table,
    CardioExerciseRecord(
      exerciseId: cardioId,
      mode: CardioBaseMode.units,
      quantity: 3000,
      durationSecs: 1200,
      rpe: 6,
      recordDate: oldUnix,
      createdAt: oldUnix,
      updatedAt: oldUnix,
    ).toMap(),
  );
  await cardioBatch.commit(noResult: true);

  // Seed 519 recent strength records (within 90 days, with same-day sets) + 1 historical (2024).
  final strengthBatch = db.batch();
  for (var i = 0; i < 519; i++) {
    final d = now.subtract(Duration(minutes: i * 120));
    final u = DateUtilities.getDateUnix(d);
    final weight = 80000 + (i % 8) * 2500;
    const reps = 5;
    strengthBatch.insert(
      ExerciseRecord.table,
      ExerciseRecord(
        exerciseId: strengthId,
        weight: weight,
        reps: reps,
        maxStrength: (weight * (1 + reps / 30)).round(),
        recordDate: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
  }
  strengthBatch.insert(
    ExerciseRecord.table,
    ExerciseRecord(
      exerciseId: strengthId,
      weight: 60000,
      reps: 5,
      maxStrength: 70000,
      recordDate: oldUnix,
      createdAt: oldUnix,
      updatedAt: oldUnix,
    ).toMap(),
  );
  await strengthBatch.commit(noResult: true);

  // Seed 519 recent weight records (within 90 days) + 1 historical (2024).
  final weightBatch = db.batch();
  for (var i = 0; i < 519; i++) {
    final d = now.subtract(Duration(minutes: i * 120));
    final u = DateUtilities.getDateUnix(d);
    weightBatch.insert(
      WeightRecord.table,
      WeightRecord(
        weight: 80000 - (i % 15) * 100,
        recordDate: u,
        createdAt: u,
        updatedAt: u,
      ).toMap(),
    );
  }
  weightBatch.insert(
    WeightRecord.table,
    WeightRecord(
      weight: 85000,
      recordDate: oldUnix,
      createdAt: oldUnix,
      updatedAt: oldUnix,
    ).toMap(),
  );
  await weightBatch.commit(noResult: true);

  return (cardioId: cardioId, strengthId: strengthId);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'optimize-launch E2E: date policy, sliver pagination, strength trend chart, and fail-fast FK snapshot validation',
    (tester) async {
      final harness = DeviceTestHarness();
      Directory? tempDir;
      try {
        await harness.launchFresh(tester);
        await harness.onboard(
          tester,
          name: 'Optimize Launch User',
          preloadWorkouts: false,
          seedPacks: const {SeedPack.fitnessLibrary},
        );

        final db = await DatabaseHelper().db;
        final seeded = await _seedHistoryScaleData(db);

        // ── Phase 1 & 2: ExerciseProgressScreen (single load owner) ─────────
        harness.router.push(Routes.exerciseProgress.name);
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('exercise-progress-type-toggle')),
        );
        await harness.pumpUntilFound(
          tester,
          find.byType(AppDateRangeFilterBar),
        );
        expect(
          tester
              .widget<AppDateRangeFilterBar>(find.byType(AppDateRangeFilterBar))
              .firstDate,
          HistoryDatePolicy.earliestDate,
        );

        await tester.tap(find.text('Cardio'));
        await tester.pump(const Duration(milliseconds: 300));
        await harness.pumpUntilFound(
          tester,
          find.text('Recent Cardio Records'),
        );
        expect(
          tester
              .widget<AppDateRangeFilterBar>(find.byType(AppDateRangeFilterBar))
              .firstDate,
          HistoryDatePolicy.earliestDate,
        );

        // ── Phase 2: Cardio detail (uncapped Chart + All preset + lazy List) ─
        harness.router.push(
          Routes.exerciseRecords.name.replaceFirst(
            ':id',
            seeded.cardioId.toString(),
          ),
        );
        await harness.pumpUntilFound(
          tester,
          find.byType(CardioExerciseRecordsChart),
        );
        expect(
          find.byKey(const ValueKey('cardio-chart-truncation-callout')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('date-preset-1w')), findsOneWidget);
        expect(find.byKey(const ValueKey('date-preset-1m')), findsOneWidget);
        expect(find.byKey(const ValueKey('date-preset-3m')), findsOneWidget);
        expect(find.byKey(const ValueKey('date-preset-1y')), findsOneWidget);
        expect(find.byKey(const ValueKey('date-preset-all')), findsOneWidget);

        // Tap "All" preset -> loads all 520 records (519 recent + 1 from 2024).
        await tester.ensureVisible(
          find.byKey(const ValueKey('date-preset-all')),
        );
        await tester.tap(find.byKey(const ValueKey('date-preset-all')));
        await harness.pumpUntilFound(tester, find.text('All time'));

        final cardioContext = tester.element(
          find.byType(CardioExerciseRecordsChart),
        );
        final exerciseRecordCubit = BlocProvider.of<ExerciseRecordCubit>(
          cardioContext,
        );
        expect(exerciseRecordCubit.state.cardioRecords.length, 520);

        // Switch Chart -> List: 0 extra queries, lazy sliver virtualization.
        await tester.ensureVisible(find.byType(AppIconsSwitch));
        await tester.tap(find.byType(AppIconsSwitch));
        await harness.pumpUntilFound(
          tester,
          find.byType(CardioExerciseRecordCard),
        );
        expect(
          tester.widgetList(find.byType(CardioExerciseRecordCard)).length,
          lessThan(25),
        );

        // Tap "3M" preset in List mode -> fetches 50 rows, then paginate once.
        await tester.ensureVisible(
          find.byKey(const ValueKey('date-preset-3m')),
        );
        await tester.tap(find.byKey(const ValueKey('date-preset-3m')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(exerciseRecordCubit.state.cardioRecords.length, 50);
        final activeCardioRange =
            exerciseRecordCubit.state.cardioRecordPagination.dateRange;
        await exerciseRecordCubit.getCardioExerciseRecords(
          exerciseId: seeded.cardioId,
          dateRange: activeCardioRange,
          pagination: const PageRequest(
            limit: HistoryDatePolicy.detailPageSize,
            offset: 50,
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(exerciseRecordCubit.state.cardioRecords.length, 100);

        // Phase 1: Select 2024 historical window and verify old record is accessible.
        tester
            .widget<AppDateRangeFilterBar>(find.byType(AppDateRangeFilterBar))
            .onRangeSelected(
              DateTimeRange(
                start: DateTime(2024, 1, 1),
                end: DateTime(2024, 12, 31),
              ),
            );
        await harness.pumpUntilFound(tester, find.textContaining('3000'));
        expect(exerciseRecordCubit.state.cardioRecords.length, 1);

        // ── Phase 2: Strength detail (uncapped EWMA trend + metric toggle) ─
        harness.router.pop();
        await tester.pump(const Duration(milliseconds: 300));
        harness.router.push(
          Routes.exerciseRecords.name.replaceFirst(
            ':id',
            seeded.strengthId.toString(),
          ),
        );
        await harness.pumpUntilFound(tester, find.byType(ExerciseRecordsChart));
        expect(
          find.byKey(const ValueKey('strength-chart-truncation-callout')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('strength-peak-metric')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('strength-trend-metric')),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Weight'));
        await tester.tap(find.text('Weight'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const ValueKey('strength-trend-metric')),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Volume'));
        await tester.tap(find.text('Volume'));
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('strength-avg-volume-metric')),
        );
        expect(
          find.byKey(const ValueKey('strength-trend-metric')),
          findsNothing,
        );

        await tester.ensureVisible(find.byType(AppIconsSwitch));
        await tester.tap(find.byType(AppIconsSwitch));
        await harness.pumpUntilFound(tester, find.byType(ExerciseRecordCard));
        expect(
          tester.widgetList(find.byType(ExerciseRecordCard)).length,
          lessThan(25),
        );

        // ── Phase 3: Weight records (uncapped Chart + All preset + lazy List) ─
        harness.router.push(Routes.weightRecords.name);
        await harness.pumpUntilFound(
          tester,
          find.text('Weight Records History'),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          find.byKey(const ValueKey('weight-chart-truncation-callout')),
          findsNothing,
        );
        expect(
          tester
              .widget<AppDateRangeFilterBar>(find.byType(AppDateRangeFilterBar))
              .firstDate,
          HistoryDatePolicy.earliestDate,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('date-preset-all')),
        );
        await tester.tap(find.byKey(const ValueKey('date-preset-all')));
        await harness.pumpUntilFound(tester, find.text('All time'));

        await tester.ensureVisible(find.byType(AppIconsSwitch));
        await tester.tap(find.byType(AppIconsSwitch));
        await harness.pumpUntilFound(tester, find.byType(WeightRecordCard));
        expect(
          tester.widgetList(find.byType(WeightRecordCard)).length,
          lessThan(25),
        );

        // ── Phase 4: Fail-fast FK backup snapshot rejection ─────────────────
        tempDir = await Directory.systemTemp.createTemp('mft_opt_launch_e2e_');
        final validSnapshotPath = p.join(tempDir.path, 'valid.db');
        await DatabaseHelper().exportSnapshotTo(validSnapshotPath);
        final decoded = await BackupDbSnapshotReader.readAndValidate(
          filePath: validSnapshotPath,
          expectedMigrationVersion: 1,
        );
        expect(decoded.totalRows, greaterThan(1500));

        final badSnapshotPath = p.join(tempDir.path, 'bad_fk.db');
        await File(validSnapshotPath).copy(badSnapshotPath);
        final badDb = await openDatabase(
          badSnapshotPath,
          singleInstance: false,
        );
        try {
          await badDb.execute('PRAGMA foreign_keys = OFF');
          final fkBatch = badDb.batch();
          for (var i = 0; i < 200; i++) {
            fkBatch.insert(
              CardioExerciseRecord.table,
              CardioExerciseRecord(
                exerciseId: 777777 + i,
                mode: CardioBaseMode.units,
                quantity: 1000,
                durationSecs: 600,
                rpe: 5,
                recordDate: DateUtilities.getDateUnix(DateTime.now()),
                createdAt: DateUtilities.getDateUnix(DateTime.now()),
                updatedAt: DateUtilities.getDateUnix(DateTime.now()),
              ).toMap(),
            );
          }
          await fkBatch.commit(noResult: true);
        } finally {
          await badDb.close();
        }

        await expectLater(
          () => BackupDbSnapshotReader.readAndValidate(
            filePath: badSnapshotPath,
            expectedMigrationVersion: 1,
          ),
          throwsA(
            isA<BackupImportValidationException>().having(
              (e) => e.message,
              'message',
              contains('foreign-key violations'),
            ),
          ),
        );
      } finally {
        if (tempDir != null && await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        await harness.dispose(tester);
      }
    },
  );
}
