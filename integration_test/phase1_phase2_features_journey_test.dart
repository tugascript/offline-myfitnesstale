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

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/services/diagnostics/local_crash_log_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_record_card.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_exercise_records_chart.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/cardio_progress_history.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/create_cardio_exercise_record_modal.dart';
import 'package:myfitnesstale/src/ui/exercises/widgets/cardio_records/latest_cardio_exercise_record.dart';
import 'package:myfitnesstale/src/ui/home/constants/welcome_quotes.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/analytics/training_muscle_volume_section.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/analytics/training_weekly_volume_chart.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

Future<void> _openProfileTab(
  WidgetTester tester,
  DeviceTestHarness harness,
) async {
  final navFinder = find.byKey(const ValueKey('main-bottom-navigation'));
  final profileTab = find.descendant(
    of: navFinder,
    matching: find.text('Profile'),
  );
  await harness.pumpUntilFound(tester, profileTab);
  for (var attempt = 0; attempt < 5; attempt++) {
    await tester.tap(profileTab);
    await tester.pump(const Duration(milliseconds: 400));
    if (tester.widget<BottomNavigationBar>(navFinder).currentIndex == 3) {
      break;
    }
  }
  await harness.pumpUntilFound(
    tester,
    find.byKey(const ValueKey('profile-edit')),
  );
}

Future<void> _openHomeTab(
  WidgetTester tester,
  DeviceTestHarness harness,
) async {
  final navFinder = find.byKey(const ValueKey('main-bottom-navigation'));
  final homeTab = find.descendant(of: navFinder, matching: find.text('Home'));
  await harness.pumpUntilFound(tester, homeTab);
  for (var attempt = 0; attempt < 5; attempt++) {
    await tester.tap(homeTab);
    await tester.pump(const Duration(milliseconds: 400));
    if (tester.widget<BottomNavigationBar>(navFinder).currentIndex == 0) {
      break;
    }
  }
  await harness.pumpUntilFound(
    tester,
    find.byKey(const ValueKey('home-welcome-quote')),
  );
}

Future<void> _seedAnalyticsWorkouts(Database db, int cardioExerciseId) async {
  final now = DateTime.now();
  final nowUnix = DateUtilities.getDateUnix(now);

  final strengthRows = await db.query(
    Exercise.table,
    where: '${ExerciseColumns.type.value} = ?',
    whereArgs: [ExerciseType.strength.value],
    limit: 1,
  );
  final strengthExerciseId = strengthRows.first['id']! as int;

  final strengthWorkoutId = await db.insert(
    Workout.table,
    Workout(
      name: 'E2E Strength Analytics',
      difficulty: Difficulty.intermediate,
      version: 1,
      totalSets: 4,
      totalReps: 32,
      editorType: EditorType.basic,
      isFavorite: false,
      muscleGroups: const {MuscleGroup.push},
      muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthSetId = await db.insert(
    WorkoutSet.table,
    WorkoutSet(
      position: 0,
      workoutId: strengthWorkoutId,
      workoutVersion: 1,
      setType: WorkoutSetType.standard,
      minSets: 4,
      recommendedRestSecs: 90,
      totalExercises: 1,
      totalReps: 32,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthWseId = await db.insert(
    WorkoutSetExercise.table,
    WorkoutSetExercise(
      workoutId: strengthWorkoutId,
      workoutVersion: 1,
      workoutSetId: strengthSetId,
      exerciseId: strengthExerciseId,
      position: 0,
      minReps: 8,
      toMaxReps: false,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthWrId = await db.insert(
    WorkoutRecord.table,
    WorkoutRecord(
      workoutId: strengthWorkoutId,
      version: 1,
      totalSets: 4,
      totalReps: 32,
      totalRestSecs: 0,
      totalVolume: 0,
      muscleGroups: const {MuscleGroup.push},
      muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
      currentSetPosition: 0,
      currentSetNumber: 1,
      currentExercisePosition: 0,
      startedAt: nowUnix - 3600,
      status: ProgressStatus.completed,
      completedAt: nowUnix,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final strengthSrId = await db.insert(
    WorkoutSetRecord.table,
    WorkoutSetRecord(
      workoutSetId: strengthSetId,
      workoutRecordId: strengthWrId,
      setNumber: 1,
      startedAt: nowUnix - 3600,
      completedAt: nowUnix,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  for (var i = 0; i < 4; i++) {
    await db.insert(
      WorkoutSetExerciseRecord.table,
      WorkoutSetExerciseRecord(
        workoutSetExerciseId: strengthWseId,
        workoutRecordId: strengthWrId,
        workoutSetRecordId: strengthSrId,
        exerciseId: strengthExerciseId,
        position: i,
        reps: 8,
        weightGrams: 80000,
        difficulty: const WorkoutSetExerciseDifficulty(
          value: 2,
          type: WorkoutSetExerciseDifficultyType.rir,
        ),
        createdAt: nowUnix,
        updatedAt: nowUnix,
      ).toMap(),
    );
  }

  final cardioWorkoutId = await db.insert(
    Workout.table,
    Workout(
      name: 'E2E Cardio Analytics',
      difficulty: Difficulty.beginner,
      version: 1,
      totalSets: 1,
      totalReps: 1,
      editorType: EditorType.cardio,
      isFavorite: false,
      muscleGroups: const {},
      muscles: const TargetMuscles(primary: {}, secondary: {}),
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioSetId = await db.insert(
    WorkoutCardioSet.table,
    WorkoutCardioSet(
      position: 0,
      workoutId: cardioWorkoutId,
      workoutVersion: 1,
      setType: CardioSetType.constant,
      restSecs: 0,
      rounds: 1,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioWcseId = await db.insert(
    WorkoutCardioSetExercise.table,
    WorkoutCardioSetExercise(
      position: 0,
      workoutId: cardioWorkoutId,
      workoutVersion: 1,
      workoutCardioSetId: cardioSetId,
      exerciseId: cardioExerciseId,
      mode: CardioBaseMode.units,
      quantity: 3000,
      createdBy: CreatedBy.user,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioWrId = await db.insert(
    WorkoutRecord.table,
    WorkoutRecord(
      workoutId: cardioWorkoutId,
      version: 1,
      totalSets: 1,
      totalReps: 1,
      totalRestSecs: 0,
      totalVolume: 0,
      muscleGroups: const {},
      muscles: const TargetMuscles(primary: {}, secondary: {}),
      currentSetPosition: 0,
      currentSetNumber: 1,
      currentExercisePosition: 0,
      startedAt: nowUnix - 1800,
      status: ProgressStatus.completed,
      completedAt: nowUnix,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  final cardioCsrId = await db.insert(
    WorkoutCardioSetRecord.table,
    WorkoutCardioSetRecord(
      workoutCardioSetId: cardioSetId,
      workoutRecordId: cardioWrId,
      roundNumber: 1,
      startedAt: nowUnix - 1800,
      completedAt: nowUnix,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
  await db.insert(
    WorkoutCardioSetExerciseRecord.table,
    WorkoutCardioSetExerciseRecord(
      workoutCardioSetExerciseId: cardioWcseId,
      workoutRecordId: cardioWrId,
      workoutCardioSetRecordId: cardioCsrId,
      exerciseId: cardioExerciseId,
      position: 0,
      mode: CardioBaseMode.units,
      quantity: 3000,
      durationSecs: 900,
      rpe: 7,
      createdAt: nowUnix,
      updatedAt: nowUnix,
    ).toMap(),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'Phase 1 & 2 E2E: quotes, cardio records, EWMA trend, analytics, crash logs, and .db round-trip',
    (tester) async {
      final crashService = LocalCrashLogService.create();
      addTearDown(() async {
        await crashService.clearCrashLogs();
        await harness.dispose(tester);
      });

      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'E2E Runner',
        preloadWorkouts: false,
        seedPacks: const {SeedPack.fitnessLibrary},
      );

      // 1. Home Random Welcome Quote — valid and session-stable across tab switch.
      final quoteFinder = find.byKey(const ValueKey('home-welcome-quote'));
      await harness.pumpUntilFound(tester, quoteFinder);
      final initialQuote = tester.widget<Text>(quoteFinder).data!;
      expect(kWelcomeQuotes, contains(initialQuote));

      await _openProfileTab(tester, harness);
      await _openHomeTab(tester, harness);
      expect(tester.widget<Text>(quoteFinder).data, initialQuote);

      // 2. Standalone Cardio Exercise Records, Chart, Auto-Complete Goal & Progress Screen.
      final helper = DatabaseHelper();
      final exerciseRepo = ExerciseRepository.create(helper);
      final recordRepo = ExerciseRecordRepository.create(helper);

      final createdEx = await exerciseRepo.createExercise(
        const ExerciseInput(
          name: 'E2E Tempo Run',
          description: Nullable('Simulator E2E cardio test'),
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
          difficulty: Nullable(Difficulty.intermediate),
        ),
      );
      expect(createdEx.isOk(), isTrue);
      final cardioExId = createdEx.value.id;

      final goalRes = await recordRepo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioExId,
          name: const Nullable('E2E 5K Goal'),
          mode: CardioBaseMode.units,
          targetQuantity: 5000,
          targetDurationSecs: 0,
          startDate: DateTime.now(),
        ),
      );
      expect(goalRes.isOk(), isTrue);

      harness.router.push('/exercises/$cardioExId');
      final logProgressBtn = find.byKey(
        const ValueKey('exercise-log-progress-button'),
      );
      await harness.pumpUntilFound(tester, logProgressBtn);
      await tester.ensureVisible(logProgressBtn);
      expect(
        find.byKey(const ValueKey('exercise-create-goal-button')),
        findsOneWidget,
      );

      await tester.tap(logProgressBtn);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('exercise-record-add')),
      );
      await tester.tap(find.byKey(const ValueKey('exercise-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateCardioExerciseRecordModal),
      );

      final qtyField = find.byKey(
        const ValueKey('cardio-record-quantity-input'),
      );
      final qtyInput = find.descendant(
        of: qtyField,
        matching: find.byType(EditableText),
      );
      await tester.enterText(qtyInput, '5000');
      await tester.pump(const Duration(milliseconds: 200));
      final saveBtn = find.byKey(const ValueKey('cardio-record-submit-button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(
        find.byKey(const ValueKey('cardio-record-submit-button')),
      );
      await harness.pumpUntilAbsent(
        tester,
        find.byType(CreateCardioExerciseRecordModal),
      );

      await harness.pumpUntilFound(
        tester,
        find.byType(LatestCardioExerciseRecord),
      );
      expect(find.textContaining('5000 m'), findsWidgets);
      await harness.pumpUntilFound(
        tester,
        find.byType(CardioExerciseRecordsChart),
      );

      // Toggle Chart -> List and confirm record card renders.
      await tester.tap(find.byType(AppIconsSwitch));
      await harness.pumpUntilFound(
        tester,
        find.byType(CardioExerciseRecordCard),
      );

      // Verify CardioGoal auto-completed in SQLite.
      final db = await helper.db;
      final goalRows = await db.query(
        CardioGoal.table,
        where: '${CardioGoalColumns.id.value} = ?',
        whereArgs: [goalRes.value.id],
      );
      expect(
        goalRows.single[CardioGoalColumns.status.value],
        ProgressStatus.completed.value,
      );

      // Return Home -> Exercise Progress -> Cardio tab shows the new record.
      await tester.tap(find.byIcon(Icons.arrow_back_ios));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('exercise-log-progress-button')),
      );
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await _openHomeTab(tester, harness);
      await harness.openQuickAction(
        tester,
        category: 'exercises',
        destination: 'exercise-progress',
        page: find.textContaining('Exercise Progress'),
      );
      final cardioToggle = find.descendant(
        of: find.byKey(const ValueKey('exercise-progress-type-toggle')),
        matching: find.text('Cardio'),
      );
      await tester.tap(cardioToggle);
      await harness.pumpUntilFound(tester, find.byType(CardioProgressHistory));
      await harness.pumpUntilFound(tester, find.text('E2E Tempo Run'));
      expect(find.textContaining('5000 m'), findsWidgets);

      // 3. Weight EWMA Trendline & Weekly Rate.
      final now = DateTime.now();
      for (var i = 0; i < 10; i++) {
        final d = now.subtract(Duration(days: 9 - i));
        final u = DateUtilities.getDateUnix(d);
        await db.insert(
          WeightRecord.table,
          WeightRecord(
            weight: 80000 - i * 100,
            recordDate: u,
            createdAt: u,
            updatedAt: u,
          ).toMap(),
        );
      }
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await _openHomeTab(tester, harness);
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.textContaining('Weight Records'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('weight-trend-metric')),
      );
      expect(
        find.byKey(const ValueKey('weight-weekly-rate-metric')),
        findsOneWidget,
      );
      expect(find.text('Need 7+ days'), findsNothing);
      expect(find.text('Trend (EWMA)'), findsOneWidget);

      // 4. Training Analytics (4W/8W/12W + Chart + Muscle Heatmap).
      await _seedAnalyticsWorkouts(db, cardioExId);
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await _openHomeTab(tester, harness);
      await harness.openQuickAction(
        tester,
        category: 'training',
        destination: 'training-analytics',
        page: find.byKey(const ValueKey('analytics-window-toggle')),
      );
      await harness.pumpUntilFound(tester, find.textContaining('2 (1S · 1C)'));
      expect(
        find.byKey(const ValueKey('analytics-sessions-metric')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-sets-metric')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-tonnage-metric')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('analytics-cardio-metric')),
        findsOneWidget,
      );
      expect(find.byType(TrainingWeeklyVolumeChart), findsOneWidget);
      expect(find.byType(TrainingMuscleVolumeSection), findsOneWidget);
      expect(find.text('High volume'), findsOneWidget);

      final setsToggle = find.descendant(
        of: find.byKey(const ValueKey('analytics-volume-metric-toggle')),
        matching: find.text('Sets'),
      );
      await tester.ensureVisible(setsToggle);
      await tester.tap(setsToggle);
      await tester.pump(const Duration(milliseconds: 300));
      for (final window in ['8W', '12W']) {
        final windowToggle = find.descendant(
          of: find.byKey(const ValueKey('analytics-window-toggle')),
          matching: find.text(window),
        );
        await tester.ensureVisible(windowToggle);
        await tester.tap(windowToggle);
        await tester.pump(const Duration(milliseconds: 400));
        await harness.pumpUntilFound(
          tester,
          find.textContaining('2 (1S · 1C)'),
        );
      }

      // 5. Local Crash Logs & Diagnostics UI (exercises real native backup exclusion).
      await crashService.clearCrashLogs();
      await crashService.recordError(
        StateError('E2E failure at /Users/test/app.db Bearer secret123'),
        StackTrace.current,
        source: 'e2e',
      );
      expect(await crashService.hasCrashLogs(), isTrue);
      final logs = await crashService.listCrashLogs();
      final logContent = await logs.first.readAsString();
      expect(logContent, isNot(contains('/Users/test')));
      expect(logContent, isNot(contains('secret123')));

      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await _openProfileTab(tester, harness);
      final diagnosticsFinder = find.byKey(
        const ValueKey('profile-crash-logs'),
      );
      await tester.scrollUntilVisible(
        diagnosticsFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('crash-logs-export')), findsOneWidget);
      final clearBtn = find.byKey(const ValueKey('crash-logs-clear'));
      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await harness.pumpUntilFound(tester, find.text('CLEAR'));
      await tester.tap(find.text('CLEAR'));
      await harness.pumpUntilFound(tester, find.text('Crash logs cleared'));
      expect(await crashService.hasCrashLogs(), isFalse);

      // 6. .db SQLite Snapshot Export & Round-Trip Atomic Restore.
      final storage = LocalFileStorageService.create();
      final importsDir = await storage.getImportsDirectory();
      final snapshotPath = p.join(importsDir.path, 'e2e_roundtrip.db');
      await helper.exportSnapshotTo(snapshotPath);

      final snapDb = await openDatabase(snapshotPath, singleInstance: false);
      try {
        await snapDb.execute('PRAGMA journal_mode = DELETE');
      } finally {
        await snapDb.close();
      }

      // Mutate profile name before restore.
      await db.update(Profile.table, {
        ProfileColumns.name.value: 'Mutated Before Restore',
      });
      final mutated = await db.query(Profile.table);
      expect(
        mutated.single[ProfileColumns.name.value],
        'Mutated Before Restore',
      );

      final backupRepo = BackupRepository.create(databaseHelper: helper);
      addTearDown(backupRepo.dispose);
      final restoreResult = await backupRepo.importBackupFromStagedFile(
        staged: StagedImportDto(
          filePath: snapshotPath,
          originalFileName: 'e2e_roundtrip.db',
          format: BackupFileFormat.sqliteSnapshot,
        ),
      );
      expect(
        restoreResult.isOk(),
        isTrue,
        reason: restoreResult.isErr() ? restoreResult.error.description : null,
      );

      final restoredProfile = await db.query(Profile.table);
      expect(restoredProfile.single[ProfileColumns.name.value], 'E2E Runner');
      final restoredCardio = await db.query(CardioExerciseRecord.table);
      expect(restoredCardio, isNotEmpty);
      expect(
        restoredCardio.first[CardioExerciseRecordColumns.quantity.value],
        5000,
      );
      expect(await File(snapshotPath).exists(), isFalse);
      // Confirm no stray non-cardio corruption.
      final cardioCheck = await db.query(CardioExercise.table);
      expect(cardioCheck, isNotEmpty);
    },
  );
}
