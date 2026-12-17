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

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/inputs/backup_config_input.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/backup/google_drive_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';

import '../test/support/backup_test_fakes.dart';
import '../test/support/test_database.dart';

class _IsolateStallProbe {
  final Stopwatch _sw = Stopwatch();
  Timer? _timer;
  int _lastTickUs = 0;
  int maxStallUs = 0;
  int stallsOver16ms = 0;

  void start() {
    _sw
      ..reset()
      ..start();
    _lastTickUs = 0;
    maxStallUs = 0;
    stallsOver16ms = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 2), (_) {
      final nowUs = _sw.elapsedMicroseconds;
      final gapUs = nowUs - _lastTickUs;
      _lastTickUs = nowUs;
      if (gapUs > maxStallUs) maxStallUs = gapUs;
      if (gapUs > 16667) stallsOver16ms++;
    });
  }

  void stop() {
    _timer?.cancel();
    _sw.stop();
  }
}

class _Stats {
  final double medianMs;
  final double p95Ms;
  final double minMs;
  final double maxMs;
  final double maxStallMs;
  final int jankFrames;

  const _Stats({
    required this.medianMs,
    required this.p95Ms,
    required this.minMs,
    required this.maxMs,
    required this.maxStallMs,
    required this.jankFrames,
  });

  static _Stats compute(
    List<double> samplesMs,
    List<double> stallsMs,
    int jank,
  ) {
    final sorted = List<double>.of(samplesMs)..sort();
    final n = sorted.length;
    final median = n.isOdd
        ? sorted[n ~/ 2]
        : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2.0;
    final p95Idx = ((n - 1) * 0.95).ceil().clamp(0, n - 1);
    final sortedStalls = List<double>.of(stallsMs)..sort();
    return _Stats(
      medianMs: median,
      p95Ms: sorted[p95Idx],
      minMs: sorted.first,
      maxMs: sorted.last,
      maxStallMs: sortedStalls.isEmpty
          ? 0
          : sortedStalls[sortedStalls.length ~/ 2],
      jankFrames: jank,
    );
  }
}

class _LatencyDriveAuthClient implements GoogleDriveAuthClient {
  int authorizeCalls = 0;
  int clearTokenCalls = 0;
  final Duration authDelay;

  _LatencyDriveAuthClient({this.authDelay = const Duration(milliseconds: 25)});

  @override
  Future<GoogleDriveAuthResult> authorize({required bool interactive}) async {
    authorizeCalls++;
    if (authDelay > Duration.zero) await Future<void>.delayed(authDelay);
    return const GoogleDriveAuthResult(accessToken: 'bench-token');
  }

  @override
  Future<void> clearToken() async {
    clearTokenCalls++;
  }
}

Future<int> _seedRealisticDatabase(Database db, {required int scale}) async {
  const now = 1764840000;
  const muscles = TargetMuscles(
    primary: {Muscle.chest, Muscle.triceps},
    secondary: {Muscle.shoulders},
  );
  const diff = WorkoutSetExerciseDifficulty(
    type: WorkoutSetExerciseDifficultyType.rpe,
    value: 8,
  );
  const pic = PictureData(
    storage: PictureStorage.files,
    uri: 'images/bench_press_1024.webp',
  );
  const vid = VideoData(
    platform: VideoPlatform.youtube,
    uri: 'https://youtu.be/bench_press',
  );
  const micros = Micronutrients(
    vitaminCMg: 12,
    calciumMg: 140,
    ironMg: 3,
    potassiumMg: 420,
  );

  // scale = 1 -> ~5,000 rows; scale = 5 -> ~25,000 rows
  final exerciseCount = 40 * scale;
  final workoutCount = 10 * scale;
  final workoutRecordCount = 80 * scale;
  final exerciseRecordCount = 450 * scale;
  final setExerciseRecordCount = 1000 * scale;
  final foodCount = 80 * scale;
  final mealLogItemCount = 600 * scale;
  final weightRecordCount = 200 * scale;

  var totalRows = 0;
  await db.transaction((txn) async {
    final batch = txn.batch();
    batch.insert(
      Profile.table,
      const Profile(
        id: 1,
        name: 'Benchmark Athlete',
        height: 180,
        gender: Gender.male,
        birthdate: 19950515,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    batch.insert(
      System.table,
      const System(
        id: 1,
        theme: ThemeType.dark,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: false,
        profileId: 1,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    batch.insert(
      RemindersConfig.table,
      const RemindersConfig(
        id: 1,
        workoutsOn: false,
        workoutsReminderTime: 480,
        weightRecordsOn: false,
        weightRecordsReminderTime: 100480,
        macroTrackingOn: false,
        macroTrackingReminderTime: 720,
        profileId: 1,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    batch.insert(
      Equipment.table,
      const Equipment(
        id: 1,
        name: 'Barbell',
        rarity: EquipmentRarity.common,
        isFavorite: true,
        picture: pic,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    totalRows += 4;

    for (var i = 1; i <= exerciseCount; i++) {
      batch.insert(
        Exercise.table,
        Exercise(
          id: i,
          name: 'Exercise $i',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
          isFavorite: i.isEven,
          picture: pic,
          video: vid,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        StrengthExercise.table,
        StrengthExercise(
          id: i,
          exerciseId: i,
          muscleGroup: MuscleGroup.push,
          muscles: muscles,
          weightProgress: ExerciseWeightProgress.positive,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        ExerciseEquipment.table,
        ExerciseEquipment(
          exerciseId: i,
          equipmentId: 1,
          createdAt: now,
        ).toMap(),
      );
      totalRows += 3;
    }

    for (var w = 1; w <= workoutCount; w++) {
      batch.insert(
        Workout.table,
        Workout(
          id: w,
          name: 'Workout $w',
          description: 'Upper push hypertrophy session $w',
          picture: pic,
          video: vid,
          muscleGroups: const {MuscleGroup.push, MuscleGroup.core},
          muscles: muscles,
          isFavorite: w.isOdd,
          difficulty: Difficulty.intermediate,
          version: 1,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        WorkoutSet.table,
        WorkoutSet(
          id: w,
          workoutId: w,
          workoutVersion: 1,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 4,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 10,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        WorkoutSetExercise.table,
        WorkoutSetExercise(
          id: w,
          position: 1,
          minReps: 8,
          maxReps: 12,
          toMaxReps: false,
          difficulty: diff,
          workoutId: w,
          workoutVersion: 1,
          workoutSetId: w,
          exerciseId: ((w - 1) % exerciseCount) + 1,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows += 3;
    }

    for (var wr = 1; wr <= workoutRecordCount; wr++) {
      final w = ((wr - 1) % workoutCount) + 1;
      batch.insert(
        WorkoutRecord.table,
        WorkoutRecord(
          id: wr,
          workoutId: w,
          version: 1,
          totalSets: 3,
          totalReps: 30,
          totalRestSecs: 180,
          totalVolume: 2400000,
          muscleGroups: const {MuscleGroup.push, MuscleGroup.core},
          muscles: muscles,
          currentSetPosition: 1,
          currentSetNumber: 3,
          currentExercisePosition: 1,
          status: ProgressStatus.completed,
          startedAt: now - wr * 3600,
          completedAt: now - wr * 3600 + 2700,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        WorkoutSetRecord.table,
        WorkoutSetRecord(
          id: wr,
          workoutRecordId: wr,
          workoutSetId: w,
          setNumber: 1,
          startedAt: now - wr * 3600,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows += 2;
    }

    for (var er = 1; er <= exerciseRecordCount; er++) {
      final exId = ((er - 1) % exerciseCount) + 1;
      batch.insert(
        ExerciseRecord.table,
        ExerciseRecord(
          id: er,
          exerciseId: exId,
          weight: 80000 + (er % 20) * 1000,
          reps: 10,
          maxStrength: 106000,
          picture: er % 5 == 0 ? pic : null,
          video: er % 10 == 0 ? vid : null,
          recordDate: now - er * 1800,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows++;
    }

    for (var ser = 1; ser <= setExerciseRecordCount; ser++) {
      final wr = ((ser - 1) % workoutRecordCount) + 1;
      final w = ((wr - 1) % workoutCount) + 1;
      final exId = ((ser - 1) % exerciseCount) + 1;
      batch.insert(
        WorkoutSetExerciseRecord.table,
        WorkoutSetExerciseRecord(
          id: ser,
          workoutRecordId: wr,
          workoutSetRecordId: wr,
          workoutSetExerciseId: w,
          exerciseId: exId,
          position: (ser % 3) + 1,
          reps: 10,
          weightGrams: 80000,
          difficulty: diff,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows++;
    }

    for (var f = 1; f <= foodCount; f++) {
      batch.insert(
        Food.table,
        Food(
          id: f,
          name: 'Food $f',
          category: FoodCategory.meatAndPoultry,
          servingSizeBaseGrams: 100,
          caloriesBase: 210,
          proteinBase: 24,
          carbsBase: 6,
          fatBase: 8,
          micros: micros,
          isFavorite: f.isEven,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        FoodPortion.table,
        FoodPortion(
          id: f,
          foodId: f,
          portionName: '100g',
          gramWeight: 100,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows += 2;
    }

    final logDays = 30 * scale;
    for (var d = 1; d <= logDays; d++) {
      final dateNum = DateUtilities.getNumericDate(
        DateTime.utc(2025, 1, 1).add(Duration(days: d)),
      );
      batch.insert(
        DailyNutritionLog.table,
        DailyNutritionLog(
          id: d,
          date: dateNum,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      batch.insert(
        MealLog.table,
        MealLog(
          id: d,
          dailyLogId: d,
          mealType: MealType.lunch,
          logTime: now - d * 86400,
          totalCalories: 600,
          totalProtein: 50,
          totalCarbs: 60,
          totalFat: 15,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows += 2;
    }

    for (var mli = 1; mli <= mealLogItemCount; mli++) {
      final foodId = ((mli - 1) % foodCount) + 1;
      final mealId = ((mli - 1) % logDays) + 1;
      batch.insert(
        MealLogItem.table,
        MealLogItem(
          id: mli,
          mealLogId: mealId,
          foodId: foodId,
          portionId: foodId,
          amount: 150,
          loggedFoodName: 'Food $foodId',
          loggedCalories: 315,
          loggedProtein: 36,
          loggedCarbs: 9,
          loggedFat: 12,
          loggedMicros: micros,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows++;
    }

    for (var w = 1; w <= weightRecordCount; w++) {
      batch.insert(
        WeightRecord.table,
        WeightRecord(
          id: w,
          weight: 78000 + (w % 25) * 100,
          recordDate: now - w * 86400,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      totalRows++;
    }

    await batch.commit(noResult: true);
  });
  return totalRows;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Backup Performance Benchmark Suite (B1-B6)', () async {
    final results = <String>[];
    results.add('\n================ BACKUP BENCHMARK RESULTS ================');

    // ------------------------------------------------------------------
    // B1 & B3: Export & Restore at Medium (scale=1) and Heavy (scale=5)
    // ------------------------------------------------------------------
    for (final scale in [1, 5]) {
      final database = TestDatabase();
      await database.initialize();
      final db = await database.db;
      final totalRows = await _seedRealisticDatabase(db, scale: scale);

      final tempDir = await Directory.systemTemp.createTemp('bench_b1_b3_');
      final storage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
      );
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
      );

      final label = scale == 1 ? 'Medium (~5k)' : 'Heavy (~25k)';
      const iterations = 7;

      // Warmup
      final warmExport = await repo.exportCompressedBackup();
      expect(warmExport.isOk(), isTrue);
      final warmFilePath = warmExport.value!.filePath!;
      final fileSizeKb = File(warmFilePath).lengthSync() / 1024.0;
      final savedBackupPath = p.join(tempDir.path, 'saved.umftbackup');
      await File(warmFilePath).copy(savedBackupPath);
      final importCopyPath = p.join(
        tempDir.path,
        'imports',
        'bench.umftbackup',
      );
      await File(importCopyPath).parent.create(recursive: true);

      // B1: Export unencrypted .umftbackup
      final expTimes = <double>[];
      final expStalls = <double>[];
      var expJank = 0;
      for (var i = 0; i < iterations; i++) {
        final probe = _IsolateStallProbe()..start();
        final sw = Stopwatch()..start();
        final res = await repo.exportCompressedBackup();
        sw.stop();
        probe.stop();
        expect(res.isOk(), isTrue);
        expTimes.add(sw.elapsedMicroseconds / 1000.0);
        expStalls.add(probe.maxStallUs / 1000.0);
        expJank += probe.stallsOver16ms;
      }
      final expStats = _Stats.compute(expTimes, expStalls, expJank);

      // B1-JSON: Export .json
      final jsonTimes = <double>[];
      final jsonStalls = <double>[];
      var jsonJank = 0;
      for (var i = 0; i < iterations; i++) {
        final probe = _IsolateStallProbe()..start();
        final sw = Stopwatch()..start();
        final res = await repo.exportDataToJson();
        sw.stop();
        probe.stop();
        expect(res.isOk(), isTrue);
        jsonTimes.add(sw.elapsedMicroseconds / 1000.0);
        jsonStalls.add(probe.maxStallUs / 1000.0);
        jsonJank += probe.stallsOver16ms;
      }
      final jsonStats = _Stats.compute(jsonTimes, jsonStalls, jsonJank);

      // B3: Restore .umftbackup
      final restTimes = <double>[];
      final restStalls = <double>[];
      var restJank = 0;
      await File(savedBackupPath).copy(importCopyPath);
      final warmImport = await repo.importBackupFromStagedFile(
        staged: StagedImportDto(
          filePath: importCopyPath,
          originalFileName: 'bench.umftbackup',
          format: BackupFileFormat.unencryptedBackup,
        ),
      );
      expect(
        warmImport.isOk(),
        isTrue,
        reason: warmImport.isErr() ? warmImport.error.description : null,
      );

      for (var i = 0; i < iterations; i++) {
        await File(savedBackupPath).copy(importCopyPath);
        final probe = _IsolateStallProbe()..start();
        final sw = Stopwatch()..start();
        final res = await repo.importBackupFromStagedFile(
          staged: StagedImportDto(
            filePath: importCopyPath,
            originalFileName: 'bench.umftbackup',
            format: BackupFileFormat.unencryptedBackup,
          ),
        );
        sw.stop();
        probe.stop();
        expect(res.isOk(), isTrue);
        restTimes.add(sw.elapsedMicroseconds / 1000.0);
        restStalls.add(probe.maxStallUs / 1000.0);
        restJank += probe.stallsOver16ms;
      }
      final restStats = _Stats.compute(restTimes, restStalls, restJank);

      // GZIP level comparison (1 vs 3 vs 6) on raw JSON bytes of this DB
      final jsonFileRes = await repo.exportDataToJson();
      final jsonBytes = await File(jsonFileRes.value!.filePath!).readAsBytes();
      final gzipLines = <String>[];
      for (final lvl in [1, 3, 6]) {
        final gzTimes = <double>[];
        var gzLen = 0;
        final codec = GZipCodec(level: lvl);
        gzLen = codec.encode(jsonBytes).length;
        for (var i = 0; i < iterations; i++) {
          final sw = Stopwatch()..start();
          gzLen = codec.encode(jsonBytes).length;
          sw.stop();
          gzTimes.add(sw.elapsedMicroseconds / 1000.0);
        }
        final st = _Stats.compute(gzTimes, const [0], 0);
        gzipLines.add(
          '  GZIP L$lvl: median=${st.medianMs.toStringAsFixed(1)}ms, '
          'size=${(gzLen / 1024).toStringAsFixed(1)}KB '
          '(${(jsonBytes.length / 1024 / 1024 / (st.medianMs / 1000)).toStringAsFixed(1)} MB/s)',
        );
      }

      results.add(
        '\n--- $label ($totalRows rows, .umftbackup=${fileSizeKb.toStringAsFixed(1)} KB, .json=${(jsonBytes.length / 1024).toStringAsFixed(1)} KB) ---',
      );
      results.add(
        'B1 Export (.umftbackup): median=${expStats.medianMs.toStringAsFixed(1)}ms, '
        'p95=${expStats.p95Ms.toStringAsFixed(1)}ms, '
        'rows/s=${(totalRows / (expStats.medianMs / 1000)).toStringAsFixed(0)}, '
        'mainStall=${expStats.maxStallMs.toStringAsFixed(1)}ms, jankFrames=${expStats.jankFrames}',
      );
      results.add(
        'B1-JSON Export (.json):  median=${jsonStats.medianMs.toStringAsFixed(1)}ms, '
        'p95=${jsonStats.p95Ms.toStringAsFixed(1)}ms, '
        'mainStall=${jsonStats.maxStallMs.toStringAsFixed(1)}ms, jankFrames=${jsonStats.jankFrames}',
      );
      results.add(
        'B3 Restore (.umftbackup): median=${restStats.medianMs.toStringAsFixed(1)}ms, '
        'p95=${restStats.p95Ms.toStringAsFixed(1)}ms, '
        'rows/s=${(totalRows / (restStats.medianMs / 1000)).toStringAsFixed(0)}, '
        'mainStall=${restStats.maxStallMs.toStringAsFixed(1)}ms, jankFrames=${restStats.jankFrames}',
      );
      results.addAll(gzipLines);

      // B2 on Heavy (scale=5) with production Argon2id
      if (scale == 5) {
        final encTimes = <double>[];
        final encStalls = <double>[];
        var encJank = 0;
        await repo.exportEncryptedBackup('bench-pass-123');
        for (var i = 0; i < 3; i++) {
          final probe = _IsolateStallProbe()..start();
          final sw = Stopwatch()..start();
          final res = await repo.exportEncryptedBackup('bench-pass-123');
          sw.stop();
          probe.stop();
          expect(res.isOk(), isTrue);
          encTimes.add(sw.elapsedMicroseconds / 1000.0);
          encStalls.add(probe.maxStallUs / 1000.0);
          encJank += probe.stallsOver16ms;
        }
        final encStats = _Stats.compute(encTimes, encStalls, encJank);
        results.add(
          'B2 Encrypted (.emftbackup prod Argon2id): median=${encStats.medianMs.toStringAsFixed(1)}ms, '
          'mainStall=${encStats.maxStallMs.toStringAsFixed(1)}ms, jankFrames=${encStats.jankFrames}',
        );
      }

      repo.dispose();
      await database.destroy();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    }

    // ------------------------------------------------------------------
    // B4: Google Drive Upload + Retention Pruning (K = 1, 5, 10 stale)
    // ------------------------------------------------------------------
    for (final staleCount in [1, 5, 10]) {
      final totalRemote = 7 + staleCount;
      final database = TestDatabase();
      await database.initialize();
      final db = await database.db;
      await _seedRealisticDatabase(db, scale: 1);

      final tempDir = await Directory.systemTemp.createTemp('bench_b4_');
      final storage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
      );

      var httpRequests = 0;
      var folderVerifyGets = 0;
      final authClient = _LatencyDriveAuthClient(
        authDelay: const Duration(milliseconds: 25),
      );
      final mockHttp = MockClient((request) async {
        httpRequests++;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final path = request.url.path;
        if (request.method == 'GET' && path == '/drive/v3/files/folder-1') {
          folderVerifyGets++;
          return http.Response(
            jsonEncode({'id': 'folder-1', 'trashed': false}),
            200,
          );
        }
        if (request.method == 'POST' && path == '/upload/drive/v3/files') {
          return http.Response(
            jsonEncode({
              'id': 'uploaded-new',
              'name': 'my_fitness_tale_backup_20261218_000000.umftbackup',
              'size': '1234',
              'modifiedTime': '2026-12-18T00:00:00.000Z',
            }),
            200,
          );
        }
        if (request.method == 'GET' && path == '/drive/v3/files') {
          final files = List.generate(totalRemote, (idx) {
            final ts = DateTime.utc(
              2026,
              12,
              18,
            ).subtract(Duration(days: idx)).toIso8601String();
            final nameTs =
                '202612${(18 - idx).toString().padLeft(2, '0')}_000000';
            return {
              'id': 'remote-$idx',
              'name': 'my_fitness_tale_backup_$nameTs.umftbackup',
              'size': '1024',
              'modifiedTime': ts,
            };
          });
          return http.Response(jsonEncode({'files': files}), 200);
        }
        if (request.method == 'DELETE') {
          return http.Response('', 204);
        }
        return http.Response('Not found', 404);
      });

      final driveDest = GoogleDriveBackupDestination(
        authClient: authClient,
        httpClient: mockHttp,
      );
      final fakeScheduler = FakeBackupSchedulerClient();
      final fakeConn = FakeNetworkConnectivityClient([ConnectivityResult.wifi]);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: fakeScheduler),
        connectivityService: NetworkConnectivityService(client: fakeConn),
        destinations: {BackupProvider.googleDrive: driveDest},
        nowProvider: () => DateTime.utc(2026, 12, 18, 1, 0, 0),
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          wifiOnly: true,
        ),
      );

      httpRequests = 0;
      folderVerifyGets = 0;
      authClient.authorizeCalls = 0;

      final sw = Stopwatch()..start();
      final runRes = await repo.runBackupNow();
      sw.stop();
      expect(runRes.isOk(), isTrue);

      results.add(
        'B4 GDrive Upload+Prune (K=$staleCount stale, 100ms RTT/25ms Auth): '
        'wall=${sw.elapsedMilliseconds}ms, httpCalls=$httpRequests, '
        'authIPCs=${authClient.authorizeCalls}, folderVerifyGets=$folderVerifyGets',
      );

      repo.dispose();
      await database.destroy();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    }

    // ------------------------------------------------------------------
    // B5: Local File Copy Throughput (8 KiB vs 128 KiB vs 256 KiB)
    // ------------------------------------------------------------------
    final b5Dir = await Directory.systemTemp.createTemp('bench_b5_');
    final src25 = File(p.join(b5Dir.path, 'src25.bin'));
    final chunk1M = Uint8List(1024 * 1024);
    for (var i = 0; i < chunk1M.length; i++) {
      chunk1M[i] = i & 0xFF;
    }
    final rafWrite = await src25.open(mode: FileMode.write);
    for (var i = 0; i < 25; i++) {
      await rafWrite.writeFrom(chunk1M);
    }
    await rafWrite.close();

    for (final bufSize in [8 * 1024, 16 * 1024, 128 * 1024, 256 * 1024]) {
      final dst = File(p.join(b5Dir.path, 'dst_$bufSize.bin'));
      final times = <double>[];
      for (var i = 0; i < 5; i++) {
        final sw = Stopwatch()..start();
        final inRaf = await src25.open();
        final outRaf = await dst.open(mode: FileMode.write);
        final buf = Uint8List(bufSize);
        while (true) {
          final n = await inRaf.readInto(buf);
          if (n == 0) break;
          await outRaf.writeFrom(buf, 0, n);
        }
        await outRaf.close();
        await inRaf.close();
        sw.stop();
        times.add(sw.elapsedMicroseconds / 1000.0);
      }
      final st = _Stats.compute(times, const [0], 0);
      results.add(
        'B5 Copy 25MB (${bufSize ~/ 1024} KiB buffer): '
        'median=${st.medianMs.toStringAsFixed(1)}ms '
        '(${(25.0 / (st.medianMs / 1000)).toStringAsFixed(1)} MB/s)',
      );
    }
    await b5Dir.delete(recursive: true);

    // ------------------------------------------------------------------
    // B6: Startup/Resume Check, exportDatabaseSnapshot, EXPLAIN QUERY PLAN
    // ------------------------------------------------------------------
    final b6Db = TestDatabase();
    await b6Db.initialize();
    final db6 = await b6Db.db;
    const now = 1764840000;
    for (var i = 1; i <= 100; i++) {
      await db6.insert(
        Backup.table,
        Backup(
          provider: i.isEven
              ? BackupProvider.googleDrive
              : BackupProvider.localFile,
          status: BackupRunStatus.completed,
          startedAt: now - i * 3600,
          finishedAt: now - i * 3600 + 5,
          path: '/tmp/b_$i.umftbackup',
          encrypted: false,
          schemaVersion: 1,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
    }
    final planRows = await db6.rawQuery(
      'EXPLAIN QUERY PLAN '
      'SELECT * FROM ${Backup.table} '
      'WHERE ${BackupColumns.status.value} = ? '
      'AND ${BackupColumns.provider.value} = ? '
      'ORDER BY ${BackupColumns.finishedAt.value} DESC, ${BackupColumns.id.value} DESC '
      'LIMIT 1',
      [BackupRunStatus.completed.value, BackupProvider.googleDrive.value],
    );
    results.add('B6 EXPLAIN QUERY PLAN (latest completed): $planRows');

    final b6Dir = await Directory.systemTemp.createTemp('bench_b6_');
    final b6Storage = LocalFileStorageService.create(
      directoryProvider: () async => b6Dir,
    );
    final b6Scheduler = FakeBackupSchedulerClient();
    final b6Conn = FakeNetworkConnectivityClient([ConnectivityResult.wifi]);
    final b6Repo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: b6Storage,
      secureStorageService: SecureStorageService(
        storage: InMemoryFlutterSecureStorage(),
      ),
      schedulerService: BackupSchedulerService(client: b6Scheduler),
      connectivityService: NetworkConnectivityService(client: b6Conn),
    );
    final b6Cubit = BackupCubit(backupRepository: b6Repo);

    final startupSw = Stopwatch()..start();
    await b6Cubit.initializeAndCheckDueBackup();
    startupSw.stop();
    results.add(
      'B6 Startup (disabled config): wall=${startupSw.elapsedMicroseconds / 1000.0}ms, '
      'schedulerSyncs=${b6Scheduler.syncCalls}, schedulerCancels=${b6Scheduler.cancelCalls}',
    );

    final snapTimes = <double>[];
    for (var i = 0; i < 5; i++) {
      final sw = Stopwatch()..start();
      final snapRes = await b6Repo.exportDatabaseSnapshot();
      sw.stop();
      expect(snapRes.isOk(), isTrue);
      snapTimes.add(sw.elapsedMicroseconds / 1000.0);
    }
    final snapStats = _Stats.compute(snapTimes, const [0], 0);
    results.add(
      'B6 exportDatabaseSnapshot (0 passkeys): median=${snapStats.medianMs.toStringAsFixed(1)}ms',
    );

    await b6Cubit.close();
    await b6Db.destroy();
    if (await b6Dir.exists()) await b6Dir.delete(recursive: true);

    results.add('==========================================================\n');
    // ignore: avoid_print
    print(results.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
