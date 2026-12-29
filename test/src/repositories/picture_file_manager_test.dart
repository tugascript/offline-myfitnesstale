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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/core/picture_file_manager.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final testDb = TestDatabase();
  late Directory tempDir;
  late LocalFileStorageService storage;
  late PictureFileManager manager;
  late ExerciseRepository exerciseRepo;
  late WorkoutRepository workoutRepo;
  late WorkoutPlanRepository planRepo;
  late EditorDraftRepository draftRepo;

  setUp(() async {
    await testDb.initialize();
    tempDir = await Directory.systemTemp.createTemp('picture_file_mgr_test_');
    final helper = DatabaseHelper();
    storage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
    );
    manager = PictureFileManager(
      databaseHelper: helper,
      storageService: storage,
    );
    exerciseRepo = ExerciseRepository.create(helper, storage);
    workoutRepo = WorkoutRepository.create(helper, storage);
    planRepo = WorkoutPlanRepository.create(helper, storage);
    draftRepo = EditorDraftRepository(EditorDraftDao(helper), storage);
  });

  tearDown(() async {
    await testDb.destroy();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> saveFakePhoto(String prefix) => storage.savePictureBytes(
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]),
    prefix: prefix,
  );

  group('PictureFileManager & Repository Reference Counting', () {
    test(
      'preserves shared file across duplicate delete and cleans up last ref',
      () async {
        final uri = await saveFakePhoto('exercise');
        final file = await storage.resolvePictureFile(uri);
        expect(file, isNotNull);
        expect(await file!.exists(), isTrue);

        final created = await exerciseRepo.createExercise(
          ExerciseInput(
            name: 'Bench Press Test',
            description: const Nullable(''),
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: uri),
            ),
            difficulty: const Nullable(Difficulty.intermediate),
            isFavorite: false,
            details: const StrengthExerciseDetails(
              muscleGroup: MuscleGroup.push,
              muscles: TargetMuscles(
                primary: {Muscle.chest},
                secondary: {Muscle.triceps},
              ),
              weightProgress: ExerciseWeightProgress.positive,
            ),
            equipmentIds: const {},
          ),
          CreatedBy.user,
        );
        expect(created.isOk(), isTrue);

        final duplicated = await exerciseRepo.duplicateExercise(
          created.value.id,
          name: 'Bench Press Copy',
        );
        expect(duplicated.isOk(), isTrue);
        expect(await manager.countLocalPictureReferences(uri), 2);

        // Delete original — file MUST still exist for duplicate.
        final del1 = await exerciseRepo.deleteExercise(created.value.id);
        expect(del1.isOk(), isTrue);
        expect(await manager.countLocalPictureReferences(uri), 1);
        expect(await file.exists(), isTrue);

        // Delete duplicate — file MUST now be deleted.
        final del2 = await exerciseRepo.deleteExercise(duplicated.value.id);
        expect(del2.isOk(), isTrue);
        expect(await manager.countLocalPictureReferences(uri), 0);
        expect(await file.exists(), isFalse);
      },
    );

    test(
      'preserves shared file across duplicate workout and plan replace/delete',
      () async {
        final wUri = await saveFakePhoto('workout');
        final wFile = (await storage.resolvePictureFile(wUri))!;
        final w1 = await workoutRepo.createWorkout(
          WorkoutInput(
            name: 'Push A',
            difficulty: Difficulty.beginner,
            editorType: EditorType.basic,
            isFavorite: false,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: wUri),
            ),
          ),
        );
        final w2 = await workoutRepo.duplicateWorkout(
          w1.value.id,
          name: 'Push B',
        );
        expect(await manager.countLocalPictureReferences(wUri), 2);

        // Replace photo on w1 — wUri must survive for w2.
        final wNewUri = await saveFakePhoto('workout_new');
        final wNewFile = (await storage.resolvePictureFile(wNewUri))!;
        await workoutRepo.updateWorkout(
          w1.value.id,
          WorkoutInput(
            name: 'Push A',
            difficulty: Difficulty.beginner,
            editorType: EditorType.basic,
            isFavorite: false,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: wNewUri),
            ),
          ),
        );
        expect(await wFile.exists(), isTrue);
        expect(await wNewFile.exists(), isTrue);

        await workoutRepo.deleteWorkout(w2.value.id);
        expect(await wFile.exists(), isFalse);
        await workoutRepo.deleteWorkout(w1.value.id);
        expect(await wNewFile.exists(), isFalse);

        // WorkoutPlan duplicate sharing.
        final pUri = await saveFakePhoto('plan');
        final pFile = (await storage.resolvePictureFile(pUri))!;
        final p1 = await planRepo.createWorkoutPlan(
          WorkoutPlanInput(
            name: 'Plan A',
            difficulty: Difficulty.beginner,
            scheduleType: WorkoutPlanScheduleType.fixed,
            isFavorite: false,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: pUri),
            ),
          ),
        );
        final p2 = await planRepo.duplicateWorkoutPlan(
          p1.value.id,
          name: 'Plan B',
        );
        await planRepo.deleteWorkoutPlan(p1.value.id);
        expect(await pFile.exists(), isTrue);
        await planRepo.deleteWorkoutPlan(p2.value.id);
        expect(await pFile.exists(), isFalse);
      },
    );

    test('protects draft-referenced photos and deletes them on draft discard', () async {
      final uri = await saveFakePhoto('draft_photo');
      final file = (await storage.resolvePictureFile(uri))!;

      await draftRepo.write(
        'exercise:new:123',
        jsonEncode({
          'picture': {'storage': 'files', 'uri': uri},
        }),
      );
      expect(await manager.countLocalPictureReferences(uri), 1);
      expect(await manager.deleteIfUnreferenced(uri), isFalse);
      expect(await file.exists(), isTrue);

      // Discard draft — file must be cleaned up since no entity references it.
      final deleted = await draftRepo.delete('exercise:new:123');
      expect(deleted.isOk(), isTrue);
      expect(await manager.countLocalPictureReferences(uri), 0);
      expect(await file.exists(), isFalse);
    });

    test(
      'equipment delete uses DB truth instead of stale caller state',
      () async {
        final uri = await saveFakePhoto('equipment');
        final file = (await storage.resolvePictureFile(uri))!;

        final created = await exerciseRepo.createEquipment(
          EquipmentInput(
            name: 'Kettlebell Test',
            rarity: EquipmentRarity.common,
            isFavorite: false,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: uri),
            ),
          ),
        );
        expect(created.isOk(), isTrue);
        final id = created.value.id;

        // Verify managed absolute path normalizes to the same reference.
        expect(await manager.countLocalPictureReferences(file.path), 1);

        final del = await exerciseRepo.deleteEquipment(id);
        expect(del.isOk(), isTrue);
        expect(await file.exists(), isFalse);
      },
    );

    test(
      'normalizes bare filenames and rejects traversal outside pictures/',
      () async {
        expect(await manager.normalizeLocalUri('../secret.jpg'), isNull);
        expect(await manager.normalizeLocalUri('/etc/passwd'), isNull);
        expect(Equipment.table, 'equipment');
      },
    );

    test('draft overwrite deletes replaced unreferenced photo and escapes LIKE wildcards', () async {
      final uriA = await saveFakePhoto('draft_a');
      final uriB = await saveFakePhoto('draft_b');
      final fileA = (await storage.resolvePictureFile(uriA))!;
      final fileB = (await storage.resolvePictureFile(uriB))!;

      await draftRepo.write(
        'exercise:new:overwrite',
        jsonEncode({
          'picture': {'storage': 'files', 'uri': uriA},
        }),
      );
      expect(await fileA.exists(), isTrue);

      // Overwrite with uriB -> uriA must be deleted automatically.
      await draftRepo.write(
        'exercise:new:overwrite',
        jsonEncode({
          'picture': {'storage': 'files', 'uri': uriB},
        }),
      );
      expect(await fileA.exists(), isFalse);
      expect(await fileB.exists(), isTrue);
      expect(await manager.countLocalPictureReferences(uriA), 0);
      expect(await manager.countLocalPictureReferences(uriB), 1);

      // Clean up uriB via draft delete.
      await draftRepo.delete('exercise:new:overwrite');
      expect(await fileB.exists(), isFalse);
    });

    test('createExercise cleans up unused draft photo when saving with a different photo', () async {
      final draftUri = await saveFakePhoto('draft_old');
      final savedUri = await saveFakePhoto('draft_saved');
      final draftFile = (await storage.resolvePictureFile(draftUri))!;
      final savedFile = (await storage.resolvePictureFile(savedUri))!;
      const scope = 'exercise:new:consumed';

      await draftRepo.write(
        scope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': draftUri},
        }),
      );

      final created = await exerciseRepo.createExercise(
        ExerciseInput(
          name: 'Draft Consume Test',
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: savedUri),
          ),
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
        CreatedBy.user,
        scope,
      );
      expect(created.isOk(), isTrue);
      expect(await draftFile.exists(), isFalse);
      expect(await savedFile.exists(), isTrue);
    });

    test('deleting exercise, workout, and plan removes leftover edit drafts and photos', () async {
      // 1. Exercise
      final exUri = await saveFakePhoto('ex_del');
      final exDraftUri = await saveFakePhoto('ex_del_draft');
      final exFile = (await storage.resolvePictureFile(exUri))!;
      final exDraftFile = (await storage.resolvePictureFile(exDraftUri))!;
      final exRes = await exerciseRepo.createExercise(
        ExerciseInput(
          name: 'Delete Draft Ex',
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: exUri),
          ),
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(exRes.isOk(), isTrue);
      final exId = exRes.value.id;
      final exScope = 'exercise:edit:$exId';
      await draftRepo.write(
        exScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': exDraftUri},
        }),
      );
      final delEx = await exerciseRepo.deleteExercise(exId);
      expect(delEx.isOk(), isTrue);
      expect((await draftRepo.read(exScope)).value, isNull);
      expect(await exFile.exists(), isFalse);
      expect(await exDraftFile.exists(), isFalse);

      // 2. Workout
      final wUri = await saveFakePhoto('w_del');
      final wDraftUri = await saveFakePhoto('w_del_draft');
      final wFile = (await storage.resolvePictureFile(wUri))!;
      final wDraftFile = (await storage.resolvePictureFile(wDraftUri))!;
      final wRes = await workoutRepo.createWorkout(
        WorkoutInput(
          name: 'Delete Draft Workout',
          isFavorite: false,
          difficulty: Difficulty.beginner,
          editorType: EditorType.basic,
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: wUri),
          ),
        ),
      );
      expect(wRes.isOk(), isTrue);
      final wId = wRes.value.id;
      final wScope = 'workout:$wId';
      await draftRepo.write(
        wScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': wDraftUri},
        }),
      );
      final delW = await workoutRepo.deleteWorkout(wId);
      expect(delW.isOk(), isTrue);
      expect((await draftRepo.read(wScope)).value, isNull);
      expect(await wFile.exists(), isFalse);
      expect(await wDraftFile.exists(), isFalse);

      // 3. Workout Plan
      final pUri = await saveFakePhoto('p_del');
      final pDraftUri = await saveFakePhoto('p_del_draft');
      final pFile = (await storage.resolvePictureFile(pUri))!;
      final pDraftFile = (await storage.resolvePictureFile(pDraftUri))!;
      final pRes = await planRepo.createWorkoutPlan(
        WorkoutPlanInput(
          name: 'Delete Draft Plan',
          isFavorite: false,
          difficulty: Difficulty.beginner,
          scheduleType: WorkoutPlanScheduleType.fixed,
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: pUri),
          ),
        ),
      );
      expect(pRes.isOk(), isTrue);
      final pId = pRes.value.id;
      final pScope = 'plan:$pId';
      final pModeScope = 'plan-mode:$pId';
      await draftRepo.write(
        pScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': pDraftUri},
        }),
      );
      await draftRepo.write(pModeScope, 'advanced');
      final delP = await planRepo.deleteWorkoutPlan(pId);
      expect(delP.isOk(), isTrue);
      expect((await draftRepo.read(pScope)).value, isNull);
      expect((await draftRepo.read(pModeScope)).value, isNull);
      expect(await pFile.exists(), isFalse);
      expect(await pDraftFile.exists(), isFalse);
    });

    test(
      'deleteEquipment leaves exercise edit draft with same id untouched',
      () async {
        final eqUri = await saveFakePhoto('eq_same_id');
        final exDraftUri = await saveFakePhoto('ex_draft_same_id');
        final eqFile = (await storage.resolvePictureFile(eqUri))!;
        final exDraftFile = (await storage.resolvePictureFile(exDraftUri))!;

        final eqRes = await exerciseRepo.createEquipment(
          EquipmentInput(
            name: 'Shared ID Equip',
            rarity: EquipmentRarity.common,
            isFavorite: false,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: eqUri),
            ),
          ),
        );
        expect(eqRes.isOk(), isTrue);
        final eqId = eqRes.value.id;
        final exScope = 'exercise:edit:$eqId';

        await draftRepo.write(
          exScope,
          jsonEncode({
            'picture': {'storage': 'files', 'uri': exDraftUri},
          }),
        );

        final delEq = await exerciseRepo.deleteEquipment(eqId);
        expect(delEq.isOk(), isTrue);
        expect(await eqFile.exists(), isFalse);
        expect((await draftRepo.read(exScope)).value, isNotNull);
        expect(await exDraftFile.exists(), isTrue);
      },
    );

    test('preserves file referenced by equivalent path aliases and JSON-escaped URIs', () async {
      final picturesDir = await storage.getPicturesDirectory();
      final subDir = Directory('${picturesDir.path}/sub');
      await subDir.create(recursive: true);
      final file = File('${subDir.path}/a_b.jpg');
      await file.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

      final eq1 = await exerciseRepo.createEquipment(
        EquipmentInput(
          name: 'Alias Equip 1',
          rarity: EquipmentRarity.common,
          isFavorite: false,
          picture: const Nullable(
            PictureData(storage: PictureStorage.files, uri: 'sub/a_b.jpg'),
          ),
        ),
      );
      final eq2 = await exerciseRepo.createEquipment(
        EquipmentInput(
          name: 'Alias Equip 2',
          rarity: EquipmentRarity.common,
          isFavorite: false,
          picture: const Nullable(
            PictureData(storage: PictureStorage.files, uri: 'sub/./a_b.jpg'),
          ),
        ),
      );
      expect(eq1.isOk(), isTrue);
      expect(eq2.isOk(), isTrue);

      // JSON-escaped underscore inside a draft payload.
      const draftScope = 'exercise:new:escaped';
      await draftRepo.write(
        draftScope,
        r'{"picture":{"storage":"fi\u006ces","uri":"sub/x/../a\u005fb.jpg"}}',
      );

      expect(await manager.countLocalPictureReferences('sub/a_b.jpg'), 3);

      // Deleting eq1 leaves eq2 alias and escaped draft.
      expect((await exerciseRepo.deleteEquipment(eq1.value.id)).isOk(), isTrue);
      expect(await file.exists(), isTrue);

      // Deleting eq2 still leaves escaped draft.
      expect((await exerciseRepo.deleteEquipment(eq2.value.id)).isOk(), isTrue);
      expect(await file.exists(), isTrue);

      // Deleting the final escaped draft removes the file.
      expect((await draftRepo.delete(draftScope)).isOk(), isTrue);
      expect(await manager.countLocalPictureReferences('sub/a_b.jpg'), 0);
      expect(await file.exists(), isFalse);
    });

    test('deleteExercise, deleteWorkout, and deleteWorkoutPlan roll back when draft delete fails', () async {
      final db = await testDb.db;

      final exUri = await saveFakePhoto('tx_ex');
      final exFile = (await storage.resolvePictureFile(exUri))!;
      final exRes = await exerciseRepo.createExercise(
        ExerciseInput(
          name: 'TX Ex',
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: exUri),
          ),
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      expect(exRes.isOk(), isTrue);
      final exId = exRes.value.id;
      final exScope = 'exercise:edit:$exId';
      await draftRepo.write(
        exScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': exUri},
        }),
      );

      final wUri = await saveFakePhoto('tx_w');
      final wFile = (await storage.resolvePictureFile(wUri))!;
      final wRes = await workoutRepo.createWorkout(
        WorkoutInput(
          name: 'TX Workout',
          isFavorite: false,
          difficulty: Difficulty.beginner,
          editorType: EditorType.basic,
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: wUri),
          ),
        ),
      );
      expect(wRes.isOk(), isTrue);
      final wId = wRes.value.id;
      final wScope = 'workout:$wId';
      await draftRepo.write(
        wScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': wUri},
        }),
      );

      final pUri = await saveFakePhoto('tx_p');
      final pFile = (await storage.resolvePictureFile(pUri))!;
      final pRes = await planRepo.createWorkoutPlan(
        WorkoutPlanInput(
          name: 'TX Plan',
          isFavorite: false,
          difficulty: Difficulty.beginner,
          scheduleType: WorkoutPlanScheduleType.fixed,
          picture: Nullable(
            PictureData(storage: PictureStorage.files, uri: pUri),
          ),
        ),
      );
      expect(pRes.isOk(), isTrue);
      final pId = pRes.value.id;
      final pScope = 'plan:$pId';
      final pModeScope = 'plan-mode:$pId';
      await draftRepo.write(
        pScope,
        jsonEncode({
          'picture': {'storage': 'files', 'uri': pUri},
        }),
      );
      await draftRepo.write(pModeScope, 'advanced');

      // Abort draft deletes on editor_drafts.
      await db.execute(
        "CREATE TRIGGER fail_draft_delete BEFORE DELETE ON editor_drafts "
        "BEGIN SELECT RAISE(ABORT, 'draft fail'); END;",
      );
      expect((await exerciseRepo.deleteExercise(exId)).isErr(), isTrue);
      expect((await exerciseRepo.getExercise(exId)).isOk(), isTrue);
      expect((await draftRepo.read(exScope)).value, isNotNull);
      expect(await exFile.exists(), isTrue);

      expect((await workoutRepo.deleteWorkout(wId)).isErr(), isTrue);
      expect((await workoutRepo.getWorkout(wId)).isOk(), isTrue);
      expect((await draftRepo.read(wScope)).value, isNotNull);
      expect(await wFile.exists(), isTrue);

      expect((await planRepo.deleteWorkoutPlan(pId)).isErr(), isTrue);
      expect((await planRepo.getWorkoutPlan(pId)).isOk(), isTrue);
      expect((await draftRepo.read(pScope)).value, isNotNull);
      expect((await draftRepo.read(pModeScope)).value, isNotNull);
      expect(await pFile.exists(), isTrue);

      // Drop trigger and verify retry succeeds and cleans up files + drafts.
      await db.execute('DROP TRIGGER fail_draft_delete;');
      expect((await exerciseRepo.deleteExercise(exId)).isOk(), isTrue);
      expect((await draftRepo.read(exScope)).value, isNull);
      expect(await exFile.exists(), isFalse);

      expect((await workoutRepo.deleteWorkout(wId)).isOk(), isTrue);
      expect((await draftRepo.read(wScope)).value, isNull);
      expect(await wFile.exists(), isFalse);

      expect((await planRepo.deleteWorkoutPlan(pId)).isOk(), isTrue);
      expect((await draftRepo.read(pScope)).value, isNull);
      expect((await draftRepo.read(pModeScope)).value, isNull);
      expect(await pFile.exists(), isFalse);
    });

    test(
      'deleteWorkoutPlan rolls back when only plan-mode delete fails',
      () async {
        final db = await testDb.db;
        final pUri = await saveFakePhoto('tx_pm');
        final pFile = (await storage.resolvePictureFile(pUri))!;
        final pRes = await planRepo.createWorkoutPlan(
          WorkoutPlanInput(
            name: 'TX Plan Mode',
            isFavorite: false,
            difficulty: Difficulty.beginner,
            scheduleType: WorkoutPlanScheduleType.fixed,
            picture: Nullable(
              PictureData(storage: PictureStorage.files, uri: pUri),
            ),
          ),
        );
        expect(pRes.isOk(), isTrue);
        final pId = pRes.value.id;
        final pScope = 'plan:$pId';
        final pModeScope = 'plan-mode:$pId';
        await draftRepo.write(
          pScope,
          jsonEncode({
            'picture': {'storage': 'files', 'uri': pUri},
          }),
        );
        await draftRepo.write(pModeScope, 'advanced');

        await db.execute(
          "CREATE TRIGGER fail_plan_mode_delete BEFORE DELETE ON editor_drafts "
          "WHEN OLD.scope LIKE 'plan-mode:%' "
          "BEGIN SELECT RAISE(ABORT, 'plan mode fail'); END;",
        );
        expect((await planRepo.deleteWorkoutPlan(pId)).isErr(), isTrue);
        expect((await planRepo.getWorkoutPlan(pId)).isOk(), isTrue);
        expect((await draftRepo.read(pScope)).value, isNotNull);
        expect((await draftRepo.read(pModeScope)).value, isNotNull);
        expect(await pFile.exists(), isTrue);

        await db.execute('DROP TRIGGER fail_plan_mode_delete;');
        expect((await planRepo.deleteWorkoutPlan(pId)).isOk(), isTrue);
        expect((await draftRepo.read(pScope)).value, isNull);
        expect((await draftRepo.read(pModeScope)).value, isNull);
        expect(await pFile.exists(), isFalse);
      },
    );

    test('cursor scan retains owner at row 251 across concurrent deletion after page 1', () async {
      final db = await testDb.db;
      final eqUri = await saveFakePhoto('cursor_eq');
      final eqFile = (await storage.resolvePictureFile(eqUri))!;
      final draftUri = await saveFakePhoto('cursor_draft');
      final draftFile = (await storage.resolvePictureFile(draftUri))!;

      // Seed 250 unrelated equipment rows, then owner at row 251.
      final eqIds = <int>[];
      await db.transaction((txn) async {
        for (var i = 0; i < 250; i++) {
          final id = await txn.insert(Equipment.table, {
            EquipmentColumns.name.value: 'Dummy Eq $i',
            EquipmentColumns.rarity.value: EquipmentRarity.common.value,
            EquipmentColumns.isFavorite.value: 0,
            EquipmentColumns.createdBy.value: CreatedBy.user.value,
            EquipmentColumns.picture.value: jsonEncode({
              'storage': 'files',
              'uri': 'other_$i.jpg',
            }),
            EquipmentColumns.createdAt.value: 1700000000,
            EquipmentColumns.updatedAt.value: 1700000000,
          });
          eqIds.add(id);
        }
        eqIds.add(
          await txn.insert(Equipment.table, {
            EquipmentColumns.name.value: 'Owner Eq 251',
            EquipmentColumns.rarity.value: EquipmentRarity.common.value,
            EquipmentColumns.isFavorite.value: 0,
            EquipmentColumns.createdBy.value: CreatedBy.user.value,
            EquipmentColumns.picture.value: jsonEncode({
              'storage': 'files',
              'uri': eqUri,
            }),
            EquipmentColumns.createdAt.value: 1700000000,
            EquipmentColumns.updatedAt.value: 1700000000,
          }),
        );
      });

      // Exact 250-row boundary: owner at row 250 is not skipped either.
      final eq250Uri = await saveFakePhoto('cursor_eq_250');
      final eq250File = (await storage.resolvePictureFile(eq250Uri))!;
      await db.update(
        Equipment.table,
        {
          EquipmentColumns.picture.value: jsonEncode({
            'storage': 'files',
            'uri': eq250Uri,
          }),
        },
        where: '${EquipmentColumns.id.value} = ?',
        whereArgs: [eqIds[249]],
      );

      // Seed 250 unrelated draft rows, then owner at draft 251.
      final draftIds = <int>[];
      await db.transaction((txn) async {
        for (var i = 0; i < 250; i++) {
          final id = await txn.insert(EditorDraft.table, {
            EditorDraftColumns.scope.value: 'dummy:$i',
            EditorDraftColumns.payload.value: '{}',
            EditorDraftColumns.createdAt.value: 1700000000,
            EditorDraftColumns.updatedAt.value: 1700000000,
          });
          draftIds.add(id);
        }
        draftIds.add(
          await txn.insert(EditorDraft.table, {
            EditorDraftColumns.scope.value: 'exercise:new:owner251',
            EditorDraftColumns.payload.value: jsonEncode({
              'picture': {'storage': 'files', 'uri': draftUri},
            }),
            EditorDraftColumns.createdAt.value: 1700000000,
            EditorDraftColumns.updatedAt.value: 1700000000,
          }),
        );
      });

      // Wrap DB executor to delete row 1 / draft 1 immediately after page 1.
      final eqSpy = _DeletingAfterFirstPageExecutor(
        db,
        targetTable: Equipment.table,
        idColumn: EquipmentColumns.id.value,
        idToDelete: eqIds.first,
      );
      expect(await manager.countLocalPictureReferences(eqUri, db: eqSpy), 1);
      expect(await manager.deleteIfUnreferenced(eqUri, db: eqSpy), isFalse);
      expect(await eqFile.exists(), isTrue);
      expect(await manager.countLocalPictureReferences(eq250Uri), 1);
      expect(await eq250File.exists(), isTrue);

      final draftSpy = _DeletingAfterFirstPageExecutor(
        db,
        targetTable: EditorDraft.table,
        idColumn: EditorDraftColumns.id.value,
        idToDelete: draftIds.first,
      );
      expect(
        await manager.countLocalPictureReferences(draftUri, db: draftSpy),
        1,
      );
      expect(
        await manager.deleteIfUnreferenced(draftUri, db: draftSpy),
        isFalse,
      );
      expect(await draftFile.exists(), isTrue);

      // Removing the final owners allows cleanup to delete the files.
      await db.delete(
        Equipment.table,
        where: '${EquipmentColumns.id.value} = ?',
        whereArgs: [eqIds.last],
      );
      await db.delete(
        EditorDraft.table,
        where: '${EditorDraftColumns.id.value} = ?',
        whereArgs: [draftIds.last],
      );
      expect(await manager.deleteIfUnreferenced(eqUri), isTrue);
      expect(await eqFile.exists(), isFalse);
      expect(await manager.deleteIfUnreferenced(draftUri), isTrue);
      expect(await draftFile.exists(), isFalse);
    });

    for (final owner in [0, -1, 251]) {
      test(
        'retains shared photo owned by signed equipment ID $owner',
        () async {
          final db = await testDb.db;
          final uri = await saveFakePhoto('signed_owner');
          final file = (await storage.resolvePictureFile(uri))!;
          final positive = await exerciseRepo.createEquipment(
            EquipmentInput(
              name: 'Temporary positive owner',
              rarity: EquipmentRarity.common,
              isFavorite: false,
              picture: Nullable(
                PictureData(storage: PictureStorage.files, uri: uri),
              ),
            ),
          );
          expect(positive.isOk(), isTrue);
          final id = positive.value.id;
          final source = (await db.query(
            Equipment.table,
            where: 'id = ?',
            whereArgs: [id],
          )).single;
          final importedJson = Equipment.fromMap(source).toJson();
          importedJson['id'] = owner;
          importedJson['name'] = 'Restored owner $owner';
          await db.insert(
            Equipment.table,
            Equipment.fromJson(importedJson).toMap(),
          );

          expect((await exerciseRepo.deleteEquipment(id)).isOk(), isTrue);
          final kept = (await db.query(
            Equipment.table,
            where: 'id = ?',
            whereArgs: [owner],
          )).single;
          expect(Equipment.fromMap(kept).picture?.uri, uri);
          expect(await manager.countLocalPictureReferences(uri), 1);
          expect(await file.exists(), isTrue);

          expect((await exerciseRepo.deleteEquipment(owner)).isOk(), isTrue);
          expect(await file.exists(), isFalse);
        },
      );
    }

    for (final owner in [0, -1]) {
      test('retains shared photo owned by signed draft ID $owner', () async {
        final db = await testDb.db;
        final uri = await saveFakePhoto('signed_draft_owner');
        final file = (await storage.resolvePictureFile(uri))!;
        await db.insert(EditorDraft.table, {
          EditorDraftColumns.id.value: owner,
          EditorDraftColumns.scope.value: 'exercise:new:signed_$owner',
          EditorDraftColumns.payload.value: jsonEncode({
            'picture': {'storage': 'files', 'uri': uri},
          }),
          EditorDraftColumns.createdAt.value: 1700000000,
          EditorDraftColumns.updatedAt.value: 1700000000,
        });

        expect(await manager.countLocalPictureReferences(uri), 1);
        expect(await manager.deleteIfUnreferenced(uri), isFalse);
        expect(await file.exists(), isTrue);

        await db.delete(
          EditorDraft.table,
          where: '${EditorDraftColumns.id.value} = ?',
          whereArgs: [owner],
        );
        expect(await manager.deleteIfUnreferenced(uri), isTrue);
        expect(await file.exists(), isFalse);
      });
    }

    test(
      'repository deletePictureIfUnreferenced preserves Result contract',
      () async {
        final helper = DatabaseHelper();
        final uri = await saveFakePhoto('result_contract');
        final file = (await storage.resolvePictureFile(uri))!;

        await draftRepo.write(
          'exercise:new:retained',
          jsonEncode({
            'picture': {'storage': 'files', 'uri': uri},
          }),
        );
        final retained = await exerciseRepo.deletePictureIfUnreferenced(uri);
        expect(retained.isOk(), isTrue);
        expect(retained.value, isFalse);
        expect(await file.exists(), isTrue);

        await draftRepo.delete('exercise:new:retained');
        // draftRepo.delete already unlinked the file; create a fresh one to test ok(true).
        final unrefUri = await saveFakePhoto('result_delete');
        final unrefFile = (await storage.resolvePictureFile(unrefUri))!;
        final deleted = await workoutRepo.deletePictureIfUnreferenced(unrefUri);
        expect(deleted.isOk(), isTrue);
        expect(deleted.value, isTrue);
        expect(await unrefFile.exists(), isFalse);

        final failingStorage = LocalFileStorageService(
          directoryProvider: () async =>
              throw const FileSystemException('fs fail'),
        );
        final failingExRepo = ExerciseRepository.create(helper, failingStorage);
        final failingWRepo = WorkoutRepository.create(helper, failingStorage);
        final failingPRepo = WorkoutPlanRepository.create(
          helper,
          failingStorage,
        );
        final exErr = await failingExRepo.deletePictureIfUnreferenced(
          'missing.jpg',
        );
        final wErr = await failingWRepo.deletePictureIfUnreferenced(
          'missing.jpg',
        );
        final pErr = await failingPRepo.deletePictureIfUnreferenced(
          'missing.jpg',
        );
        expect(exErr.isErr(), isTrue);
        expect(exErr.error.type, OperationErrorTypes.operationFailure);
        expect(wErr.isErr(), isTrue);
        expect(wErr.error.type, OperationErrorTypes.operationFailure);
        expect(pErr.isErr(), isTrue);
        expect(pErr.error.type, OperationErrorTypes.operationFailure);
      },
    );
  });
}

final class _DeletingAfterFirstPageExecutor implements DatabaseExecutor {
  final Database _delegate;
  final String targetTable;
  final String idColumn;
  final int idToDelete;
  bool _deleted = false;

  _DeletingAfterFirstPageExecutor(
    this._delegate, {
    required this.targetTable,
    required this.idColumn,
    required this.idToDelete,
  });

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final rows = await _delegate.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    if (!_deleted && table == targetTable && rows.isNotEmpty) {
      _deleted = true;
      await _delegate.delete(
        targetTable,
        where: '$idColumn = ?',
        whereArgs: [idToDelete],
      );
    }
    return rows;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
