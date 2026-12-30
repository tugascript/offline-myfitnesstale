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

import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/cardio_exercise_record_model.dart';
import '../../models/sqlite/cardio_goal_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_record_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/sqlite/editor_draft_dao.dart';
import '../../services/sqlite/join_dao.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/isolate_mapper.dart';
import '../../utils/json_data.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/picture_file_manager.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/equipment_dto.dart';
import './dtos/exercise_dto.dart';
import './exercise_details_loader.dart';
import './inputs/equipment_input.dart';
import './inputs/exercise_input.dart';

final class ExerciseRepository implements Repository {
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;
  final Dao<Equipment> _equipmentDao;
  final JoinDao<ExerciseEquipment, Equipment, Exercise>
  _exerciseEquipmentJoinDao;
  final Dao<CardioExerciseRecord> _cardioExerciseRecordDao;
  final EditorDraftDao _editorDraftDao;
  final PictureFileManager _pictureFileManager;

  final Logger _logger = Logger('ExerciseRepository');

  ExerciseRepository({
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
    required this._equipmentDao,
    required this._exerciseEquipmentJoinDao,
    required this._cardioExerciseRecordDao,
    EditorDraftDao? editorDraftDao,
    LocalFileStorageService? localFileStorageService,
  }) : _editorDraftDao =
           editorDraftDao ?? EditorDraftDao(_exerciseDao.databaseHelper),
       _pictureFileManager = PictureFileManager(
         databaseHelper: _exerciseDao.databaseHelper,
         storageService: localFileStorageService,
       );

  Future<Result<String, ServiceError<OperationErrorTypes>>> savePictureBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    try {
      return ok(
        await _pictureFileManager.saveUploadedBytes(bytes, prefix: prefix),
      );
    } catch (e, st) {
      _logger.warning('Failed to save picture for prefix=$prefix', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to save picture',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  deletePictureIfUnreferenced(String? uri) =>
      _pictureFileManager.deleteIfUnreferencedResult(uri);

  factory ExerciseRepository.create([
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? localFileStorageService,
  ]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return ExerciseRepository(
      exerciseDao: Dao(
        databaseHelper: helper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      ),
      strengthExerciseDao: Dao(
        databaseHelper: helper,
        tableName: StrengthExercise.table,
        fromMap: StrengthExercise.fromMap,
      ),
      cardioExerciseDao: Dao(
        databaseHelper: helper,
        tableName: CardioExercise.table,
        fromMap: CardioExercise.fromMap,
      ),
      equipmentDao: Dao(
        databaseHelper: helper,
        tableName: Equipment.table,
        fromMap: Equipment.fromMap,
      ),
      exerciseEquipmentJoinDao: JoinDao(
        databaseHelper: helper,
        tableName: ExerciseEquipment.table,
        primaryKeys: ExerciseEquipment.primaryKeys,
        fromMap: ExerciseEquipment.fromMap,
        joinTableName: Equipment.table,
        joinFromMap: Equipment.fromMap,
        reverseTableName: Exercise.table,
        reverseFromMap: Exercise.fromMap,
      ),
      cardioExerciseRecordDao: Dao(
        databaseHelper: helper,
        tableName: CardioExerciseRecord.table,
        fromMap: CardioExerciseRecord.fromMap,
      ),
      editorDraftDao: EditorDraftDao(helper),
      localFileStorageService: localFileStorageService,
    );
  }

  Future<Result<bool, ServiceError<T>>> _isCardioExerciseReferenced<
    T extends ErrorTypes
  >(int exerciseId, T failureType, [Transaction? trx]) async {
    try {
      final rows = await _cardioExerciseRecordDao.rawQuery(
        'SELECT ('
        'EXISTS(SELECT 1 FROM ${WorkoutCardioSetExercise.table} '
        'WHERE ${WorkoutCardioSetExerciseColumns.exerciseId.equal}) OR '
        'EXISTS(SELECT 1 FROM ${WorkoutCardioSetExerciseRecord.table} '
        'WHERE ${WorkoutCardioSetExerciseRecordColumns.exerciseId.equal}) OR '
        'EXISTS(SELECT 1 FROM ${CardioGoal.table} '
        'WHERE ${CardioGoalColumns.exerciseId.equal}) OR '
        'EXISTS(SELECT 1 FROM ${CardioExerciseRecord.table} '
        'WHERE ${CardioExerciseRecordColumns.exerciseId.equal})'
        ') AS is_referenced',
        arguments: [exerciseId, exerciseId, exerciseId, exerciseId],
        trx: trx,
      );
      final value = rows.firstOrNull?['is_referenced'];
      return ok(value == 1 || value == true);
    } catch (e) {
      _logger.severe(
        "Failed to check cardio references for exercise id: $exerciseId",
        e,
      );
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to check exercise references',
        ),
      );
    }
  }

  Result<ExerciseDetails, ServiceError<T>> _normalizeDetails<
    T extends ErrorTypes
  >(ExerciseDetails details, T invalidInputType) {
    return switch (details) {
      StrengthExerciseDetails() => ok(details),
      CardioExerciseDetails(:final unit) => () {
        final trimmedUnit = unit.trim();
        if (trimmedUnit.isEmpty) {
          return err<ExerciseDetails, ServiceError<T>>(
            ServiceError(
              type: invalidInputType,
              description: 'Cardio unit cannot be empty',
            ),
          );
        }
        return ok<ExerciseDetails, ServiceError<T>>(
          details.copyWith(unit: trimmedUnit),
        );
      }(),
    };
  }

  Future<Result<void, ServiceError<T>>>
  _insertExerciseDetails<T extends ErrorTypes>({
    required int exerciseId,
    required ExerciseDetails details,
    required Transaction txn,
    required T failureType,
    required String failureDescription,
  }) async {
    try {
      final int subtypeId = switch (details) {
        final StrengthExerciseDetails strengthDetails =>
          await _strengthExerciseDao.insert(
            StrengthExercise.fromDetails(
              exerciseId: exerciseId,
              details: strengthDetails,
            ),
            txn,
          ),
        final CardioExerciseDetails cardioDetails =>
          await _cardioExerciseDao.insert(
            CardioExercise.fromDetails(
              exerciseId: exerciseId,
              details: cardioDetails,
            ),
            txn,
          ),
      };
      if (subtypeId <= 0) {
        _logger.severe(
          'Failed to insert ${details.type.value} details for exercise id: $exerciseId',
        );
        return err(
          ServiceError(type: failureType, description: failureDescription),
        );
      }
      return ok(null);
    } catch (e) {
      _logger.severe(
        'Failed to insert ${details.type.value} details for exercise id: $exerciseId',
        e,
      );
      return err(
        ServiceError(type: failureType, description: failureDescription),
      );
    }
  }

  Result<void, ServiceError<OperationErrorTypes>> _applyExerciseFilters(
    WhereBuilder query, {
    String? name,
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    Difficulty? difficulty,
    int? equipmentId,
    bool isFavorite = false,
    CreatedBy? createdBy,
  }) {
    final bool hasStrengthFilter = muscleGroup != null;
    final bool hasCardioFilter =
        cardioBaseMode != null || cardioUnitType != null;
    if ((hasStrengthFilter && hasCardioFilter) ||
        (type == ExerciseType.cardio && hasStrengthFilter) ||
        (type == ExerciseType.strength && hasCardioFilter)) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Exercise type conflicts with subtype filters',
        ),
      );
    }

    final trimmedName = name?.trim();
    if (trimmedName != null && trimmedName.isNotEmpty) {
      query.and(ExerciseColumns.name.like, '%$trimmedName%');
    }
    if (type != null) {
      query.and(ExerciseColumns.type.equal, type.value);
    }
    if (muscleGroup != null) {
      if (type == null) {
        query.and(ExerciseColumns.type.equal, ExerciseType.strength.value);
      }
      query.and(
        '${ExerciseColumns.id.value} IN ('
        'SELECT ${StrengthExerciseColumns.exerciseId.value} '
        'FROM ${StrengthExercise.table} '
        'WHERE ${StrengthExerciseColumns.muscleGroup.equal}'
        ')',
        muscleGroup.value,
      );
    }
    if (cardioBaseMode != null) {
      if (type == null) {
        query.and(ExerciseColumns.type.equal, ExerciseType.cardio.value);
      }
      query.and(
        '${ExerciseColumns.id.value} IN ('
        'SELECT ${CardioExerciseColumns.exerciseId.value} '
        'FROM ${CardioExercise.table} '
        'WHERE ${CardioExerciseColumns.defaultMode.equal}'
        ')',
        cardioBaseMode.value,
      );
    }
    if (cardioUnitType != null) {
      if (type == null) {
        query.and(ExerciseColumns.type.equal, ExerciseType.cardio.value);
      }
      query.and(
        '${ExerciseColumns.id.value} IN ('
        'SELECT ${CardioExerciseColumns.exerciseId.value} '
        'FROM ${CardioExercise.table} '
        'WHERE ${CardioExerciseColumns.unitType.equal}'
        ')',
        cardioUnitType.value,
      );
    }
    if (isFavorite) {
      query.and(ExerciseColumns.isFavorite.equal, 1);
    }
    if (difficulty != null) {
      query.and(ExerciseColumns.difficulty.equal, difficulty.value);
    }
    if (createdBy != null) {
      query.and(ExerciseColumns.createdBy.equal, createdBy.value);
    }
    if (equipmentId != null) {
      query.and(
        '${ExerciseColumns.id.value} IN ('
        'SELECT ${ExerciseEquipmentColumns.exerciseId.value} '
        'FROM ${ExerciseEquipment.table} '
        'WHERE ${ExerciseEquipmentColumns.equipmentId.equal}'
        ')',
        equipmentId,
      );
    }
    return ok(null);
  }

  Future<Result<PaginatedDto<ExerciseDto>, ServiceError<OperationErrorTypes>>>
  getExercises({
    String? name,
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    Difficulty? difficulty,
    int? equipmentId,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info("Getting exercises...");
    final WhereBuilder query = WhereBuilder();
    final filterResult = _applyExerciseFilters(
      query,
      name: name,
      type: type,
      muscleGroup: muscleGroup,
      cardioBaseMode: cardioBaseMode,
      cardioUnitType: cardioUnitType,
      difficulty: difficulty,
      equipmentId: equipmentId,
      isFavorite: isFavorite,
      createdBy: createdBy,
    );
    if (filterResult.isErr()) {
      return err(filterResult.error);
    }

    final pageRequestResult = validatePageRequest(
      limit: limit,
      offset: offset,
      invalidInputType: OperationErrorTypes.invalidInput,
    );
    if (pageRequestResult.isErr()) return err(pageRequestResult.error);

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _exerciseDao,
        pagination: pageRequestResult.value,
        where: query.where,
        whereArgs: query.args,
        orderBy: [ExerciseColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (exercises, total) = pageResult.value;
      final detailsResult = await loadExerciseDetailsMap(
        failureType: OperationErrorTypes.operationFailure,
        exercises: exercises,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      final detailsMap = detailsResult.value;
      _logger.info("Found ${exercises.length} exercises");
      return ok(
        PaginatedDto.mapData<ExerciseDto, Exercise>(
          data: exercises,
          mapper: (e) => ExerciseDto.fromModel(e, details: detailsMap[e.id!]!),
          limit: limit,
          offset: offset,
          total: total,
        ),
      );
    } catch (e) {
      _logger.severe("Failed to get exercises", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get exercises',
        ),
      );
    }
  }

  Future<Result<List<ExerciseDto>, ServiceError<OperationErrorTypes>>>
  getAllExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = "",
    bool isFavorite = false,
  }) async {
    _logger.info("Getting all exercises...");
    final WhereBuilder query = WhereBuilder();
    final filterResult = _applyExerciseFilters(
      query,
      name: name,
      type: type,
      muscleGroup: muscleGroup,
      cardioBaseMode: cardioBaseMode,
      cardioUnitType: cardioUnitType,
      isFavorite: isFavorite,
    );
    if (filterResult.isErr()) {
      return err(filterResult.error);
    }

    try {
      final List<Exercise> exercises = await _exerciseDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [ExerciseColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      final hydratedResult = await hydrateExerciseDtos(
        failureType: OperationErrorTypes.operationFailure,
        exercises: exercises,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      if (hydratedResult.isErr()) return err(hydratedResult.error);
      _logger.info("Found ${exercises.length} exercises");
      return ok(hydratedResult.value);
    } catch (e) {
      _logger.severe("Failed to get all exercises", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get all exercises',
        ),
      );
    }
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>> getExercise(
    int id,
  ) async {
    _logger.info("Getting exercise with id: $id");
    try {
      final Exercise? exercise = await _exerciseDao.selectOne(id);
      if (exercise == null) {
        _logger.info("Exercise with id: $id not found");
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise not found',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) {
        return err(detailsResult.error);
      }

      _logger.info(
        "Found exercise with id: $id, Getting the equipments for the exercise",
      );
      return await _hydrateFullExerciseDto(exercise);
    } catch (e) {
      _logger.severe("Failed to get exercise with id: $id", e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get exercise',
        ),
      );
    }
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>>
  _hydrateFullExerciseDto(Exercise exercise, [Transaction? txn]) async {
    try {
      final id = exercise.id!;
      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        trx: txn,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);

      final List<Equipment> equipments = await _exerciseEquipmentJoinDao
          .selectJoined(id, null, txn);
      bool isCardioUnitLocked = false;
      if (exercise.type == ExerciseType.cardio) {
        final referencedResult = await _isCardioExerciseReferenced(
          id,
          SingleErrorTypes.operationFailure,
          txn,
        );
        if (referencedResult.isErr()) return err(referencedResult.error);
        isCardioUnitLocked = referencedResult.value;
      }

      return ok(
        ExerciseDto.fromModel(
          exercise,
          details: detailsResult.value,
          equipments: equipments.map((e) => EquipmentDto.fromModel(e)).toList(),
          isCardioUnitLocked: isCardioUnitLocked,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to load exercise details for ${exercise.id}', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load exercise details',
        ),
      );
    }
  }

  Future<Result<List<Equipment>, ServiceError<SingleErrorTypes>>>
  _loadValidatedEquipments(Set<int> equipmentIds, Transaction txn) async {
    if (equipmentIds.isEmpty) return ok(const []);
    final equipmentsResult = await selectManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _equipmentDao,
      column: EquipmentColumns.id,
      values: equipmentIds,
      trx: txn,
    );
    if (equipmentsResult.isErr()) return err(equipmentsResult.error);
    final equipments = equipmentsResult.value;
    if (equipments.length != equipmentIds.length) {
      _logger.info(
        "Not all equipments were found, ${equipments.length} equipments found, ${equipmentIds.length} equipments expected",
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.notFound,
          description: 'Not all equipments were found',
        ),
      );
    }
    return ok(equipments);
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _insertEquipmentLinks(
    int exerciseId,
    Set<int> equipmentIds,
    Transaction txn, {
    required String failureDescription,
  }) async {
    if (equipmentIds.isEmpty) return ok(null);
    try {
      await _exerciseEquipmentJoinDao.insertMany(
        equipmentIds
            .map(
              (e) => ExerciseEquipment.create(
                exerciseId: exerciseId,
                equipmentId: e,
              ),
            )
            .toList(),
        txn,
      );
      return ok(null);
    } catch (e) {
      _logger.severe(
        'Failed to insert equipment links for exercise $exerciseId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Future<Result<Map<int, Exercise>, ServiceError<OperationErrorTypes>>>
  getExercisesByIdsLoader(List<int> ids) async {
    final exercises = await selectManyInChunks(
      failureType: OperationErrorTypes.operationFailure,
      dao: _exerciseDao,
      column: ExerciseColumns.id,
      values: ids,
    );
    if (exercises.isErr()) return err(exercises.error);

    return ok({for (final exercise in exercises.value) exercise.id!: exercise});
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>> createExercise(
    ExerciseInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    _logger.info("Creating exercise with name: ${input.name}");
    final normalizedDetailsResult = _normalizeDetails(
      input.details,
      SingleErrorTypes.invalidInput,
    );
    if (normalizedDetailsResult.isErr()) {
      return err(normalizedDetailsResult.error);
    }
    final ExerciseDetails normalizedDetails = normalizedDetailsResult.value;

    final Exercise exercise = Exercise.create(
      name: input.name,
      type: normalizedDetails.type,
      description: input.description.value,
      picture: input.picture.value,
      video: input.video.value,
      isFavorite: input.isFavorite,
      difficulty: input.difficulty.value,
      createdBy: createdBy,
    );

    String? consumedDraftPayload;
    final result = await runResultTransaction<ExerciseDto, SingleErrorTypes>(
      dao: _exerciseDao,
      logger: _logger,
      failureType: SingleErrorTypes.operationFailure,
      failureDescription: 'Failed to create exercise',
      action: (txn) async {
        final equipmentsResult = await _loadValidatedEquipments(
          input.equipmentIds,
          txn,
        );
        if (equipmentsResult.isErr()) return err(equipmentsResult.error);
        final equipments = equipmentsResult.value;

        final int exerciseId = await _exerciseDao.insert(exercise, txn);
        if (exerciseId <= 0) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Failed to create exercise',
            ),
          );
        }

        final detailsInsertResult = await _insertExerciseDetails(
          exerciseId: exerciseId,
          details: normalizedDetails,
          txn: txn,
          failureType: SingleErrorTypes.operationFailure,
          failureDescription: 'Failed to create exercise',
        );
        if (detailsInsertResult.isErr()) {
          return err(detailsInsertResult.error);
        }

        final linksResult = await _insertEquipmentLinks(
          exerciseId,
          input.equipmentIds,
          txn,
          failureDescription: 'Failed to create exercise',
        );
        if (linksResult.isErr()) return err(linksResult.error);
        if (draftScope != null && draftScope.isNotEmpty) {
          consumedDraftPayload = await _editorDraftDao.deleteReturningPayload(
            draftScope,
            txn,
          );
        }

        _logger.info("Created exercise with id: $exerciseId");
        return ok(
          ExerciseDto.fromModel(
            exercise.copyWith(id: Nullable(exerciseId)),
            details: normalizedDetails,
            equipments: equipments
                .map((e) => EquipmentDto.fromModel(e))
                .toList(),
          ),
        );
      },
    );
    if (result.isOk() && consumedDraftPayload != null) {
      await _pictureFileManager.cleanupDraftPayloadPictures(
        consumedDraftPayload,
        newPicture: input.picture.value,
      );
    }
    return result;
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>> duplicateExercise(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating exercise with id: $id');
    return runResultTransaction(
      dao: _exerciseDao,
      logger: _logger,
      failureType: SingleErrorTypes.operationFailure,
      failureDescription: 'Failed to duplicate exercise',
      logMessage: 'Failed to duplicate exercise with id: $id',
      action: (txn) async {
        final source = await _exerciseDao.selectOne(id, txn);
        if (source == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise not found',
            ),
          );
        }

        final detailsResult = await loadExerciseDetails(
          failureType: SingleErrorTypes.operationFailure,
          exercise: source,
          strengthExerciseDao: _strengthExerciseDao,
          cardioExerciseDao: _cardioExerciseDao,
          trx: txn,
        );
        if (detailsResult.isErr()) {
          return err(detailsResult.error);
        }
        final details = detailsResult.value;

        final resolvedNameResult = await resolveDuplicateName(
          dao: _exerciseDao,
          nameColumn: ExerciseColumns.name,
          sourceName: source.name,
          entityLabel: 'exercise',
          requestedName: name,
          trx: txn,
        );
        if (resolvedNameResult.isErr()) {
          return err(resolvedNameResult.error);
        }
        final resolvedName = resolvedNameResult.value;

        final equipments = await _exerciseEquipmentJoinDao.selectJoined(
          id,
          null,
          txn,
        );

        final cloned = Exercise.create(
          name: resolvedName,
          type: source.type,
          description: source.description,
          picture: source.picture,
          video: source.video,
          isFavorite: false,
          difficulty: source.difficulty,
          createdBy: CreatedBy.user,
        );
        final newId = await _exerciseDao.insert(cloned, txn);
        if (newId <= 0) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Failed to duplicate exercise',
            ),
          );
        }

        final detailsInsertResult = await _insertExerciseDetails(
          exerciseId: newId,
          details: details,
          txn: txn,
          failureType: SingleErrorTypes.operationFailure,
          failureDescription: 'Failed to duplicate exercise',
        );
        if (detailsInsertResult.isErr()) {
          return err(detailsInsertResult.error);
        }

        if (equipments.isNotEmpty) {
          final joinRows = equipments
              .map(
                (e) => ExerciseEquipment.create(
                  exerciseId: newId,
                  equipmentId: e.id!,
                ),
              )
              .toList();
          await _exerciseEquipmentJoinDao.insertMany(joinRows, txn);
        }

        return ok(
          ExerciseDto.fromModel(
            cloned.copyWith(id: Nullable(newId)),
            details: details,
            equipments: equipments
                .map((e) => EquipmentDto.fromModel(e))
                .toList(),
          ),
        );
      },
    );
  }

  Future<Result<List<ExerciseDto>, ServiceError<OperationErrorTypes>>>
  createExercises(
    List<ExerciseInput> exerciseInputs, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) async {
    _logger.info("Creating ${exerciseInputs.length} exercises...");
    final List<ExerciseDetails> normalizedDetails = [];
    for (final exerciseInput in exerciseInputs) {
      final result = _normalizeDetails(
        exerciseInput.details,
        OperationErrorTypes.invalidInput,
      );
      if (result.isErr()) {
        return err(result.error);
      }
      normalizedDetails.add(result.value);
    }

    try {
      Future<Result<List<ExerciseDto>, ServiceError<OperationErrorTypes>>>
      create(Transaction txn) async {
        final List<ExerciseDto> exercises = [];
        final Set<int> allEquipmentIds = {
          for (final input in exerciseInputs) ...input.equipmentIds,
        };
        final Map<int, EquipmentDto> equipmentMap = {};
        if (allEquipmentIds.isNotEmpty) {
          final fetchedResult = await selectManyInChunks(
            failureType: OperationErrorTypes.operationFailure,
            dao: _equipmentDao,
            column: EquipmentColumns.id,
            values: allEquipmentIds,
            trx: txn,
          );
          if (fetchedResult.isErr()) return err(fetchedResult.error);
          final fetched = fetchedResult.value;
          if (fetched.length != allEquipmentIds.length) {
            _logger.info(
              "Not all equipments were found, ${fetched.length} equipments found, ${allEquipmentIds.length} equipments expected",
            );
            return err(
              const ServiceError(
                type: OperationErrorTypes.invalidInput,
                description: 'Not all equipments were found',
              ),
            );
          }
          for (final eq in fetched) {
            equipmentMap[eq.id!] = EquipmentDto.fromModel(eq);
          }
        }

        final List<ExerciseEquipment> allJoinRows = [];
        final List<Exercise> exerciseModels = [
          for (int index = 0; index < exerciseInputs.length; index++)
            Exercise.create(
              name: exerciseInputs[index].name,
              type: normalizedDetails[index].type,
              description: exerciseInputs[index].description.value,
              picture: exerciseInputs[index].picture.value,
              video: exerciseInputs[index].video.value,
              difficulty: exerciseInputs[index].difficulty.value,
              isFavorite: exerciseInputs[index].isFavorite,
              createdBy: createdBy,
            ),
        ];
        final exerciseIds = await _exerciseDao.insertManyReturningIds(
          exerciseModels,
          txn,
        );
        final strengthModels = <StrengthExercise>[];
        final cardioModels = <CardioExercise>[];

        for (int index = 0; index < exerciseInputs.length; index++) {
          final exerciseInput = exerciseInputs[index];
          final details = normalizedDetails[index];
          final exercise = exerciseModels[index];
          final id = exerciseIds[index];

          switch (details) {
            case final StrengthExerciseDetails strengthDetails:
              strengthModels.add(
                StrengthExercise.fromDetails(
                  exerciseId: id,
                  details: strengthDetails,
                ),
              );
            case final CardioExerciseDetails cardioDetails:
              cardioModels.add(
                CardioExercise.fromDetails(
                  exerciseId: id,
                  details: cardioDetails,
                ),
              );
          }

          if (exerciseInput.equipmentIds.isEmpty) {
            exercises.add(
              ExerciseDto.fromModel(
                exercise.copyWith(id: Nullable(id)),
                details: details,
              ),
            );
            continue;
          }

          final List<EquipmentDto> equipments = [];
          for (final equipmentId in exerciseInput.equipmentIds) {
            allJoinRows.add(
              ExerciseEquipment.create(
                equipmentId: equipmentId,
                exerciseId: id,
              ),
            );
            final eqDto = equipmentMap[equipmentId];
            if (eqDto != null) {
              equipments.add(eqDto);
            }
          }

          exercises.add(
            ExerciseDto.fromModel(
              exercise.copyWith(id: Nullable(id)),
              details: details,
              equipments: equipments,
            ),
          );
        }

        if (strengthModels.isNotEmpty) {
          await _strengthExerciseDao.insertManyReturningIds(
            strengthModels,
            txn,
          );
        }
        if (cardioModels.isNotEmpty) {
          await _cardioExerciseDao.insertManyReturningIds(cardioModels, txn);
        }
        if (allJoinRows.isNotEmpty) {
          await _exerciseEquipmentJoinDao.insertMany(allJoinRows, txn);
        }

        return ok(exercises);
      }

      return await runInTransactionOrSavepoint(
        dao: _exerciseDao,
        savepoint: 'mft_create_exercises',
        transaction: transaction,
        action: create,
      );
    } catch (e) {
      _logger.severe("Failed to create exercises", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create exercises',
        ),
      );
    }
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>> updateExercise(
    int id,
    ExerciseInput input, {
    String? draftScope,
  }) async {
    _logger.info("Updating exercise with id: $id");
    final normalizedDetailsResult = _normalizeDetails(
      input.details,
      SingleErrorTypes.invalidInput,
    );
    if (normalizedDetailsResult.isErr()) {
      return err(normalizedDetailsResult.error);
    }

    final ExerciseDetails normalizedDetails = normalizedDetailsResult.value;

    PictureData? previousPicture;
    String? consumedDraftPayload;
    final result = await runResultTransaction<ExerciseDto, SingleErrorTypes>(
      dao: _exerciseDao,
      logger: _logger,
      failureType: SingleErrorTypes.operationFailure,
      failureDescription: 'Failed to update exercise',
      logMessage: 'Failed to update exercise with id: $id',
      action: (txn) async {
        final Exercise? exercise = await _exerciseDao.selectOne(id, txn);
        if (exercise == null) {
          _logger.info("Exercise with id: $id not found");
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise not found',
            ),
          );
        }
        previousPicture = exercise.picture;

        if (exercise.createdBy == CreatedBy.system) {
          _logger.warning('Attempted to modify machine-authored exercise $id');
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cannot modify machine-authored exercise',
            ),
          );
        }

        if (exercise.type != normalizedDetails.type) {
          _logger.info(
            "Rejected exercise type change for id: $id from ${exercise.type.value} to ${normalizedDetails.type.value}",
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Exercise type cannot be changed after creation',
            ),
          );
        }

        StrengthExercise? existingStrength;
        CardioExercise? existingCardio;
        bool isCardioUnitLocked = false;

        switch (normalizedDetails) {
          case StrengthExerciseDetails():
            final rows = await _strengthExerciseDao.selectMany(
              where: StrengthExerciseColumns.exerciseId.equal,
              whereArgs: [id],
              limit: 1,
              trx: txn,
            );
            if (rows.isEmpty) {
              _logger.severe(
                'Missing strength_exercises row when updating exercise id: $id',
              );
              return err(
                const ServiceError(
                  type: SingleErrorTypes.operationFailure,
                  description: 'Failed to update exercise',
                ),
              );
            }
            existingStrength = rows.first;
          case final CardioExerciseDetails nextCardio:
            final rows = await _cardioExerciseDao.selectMany(
              where: CardioExerciseColumns.exerciseId.equal,
              whereArgs: [id],
              limit: 1,
              trx: txn,
            );
            if (rows.isEmpty) {
              _logger.severe(
                'Missing cardio_exercises row when updating exercise id: $id',
              );
              return err(
                const ServiceError(
                  type: SingleErrorTypes.operationFailure,
                  description: 'Failed to update exercise',
                ),
              );
            }
            existingCardio = rows.first;

            final referencedResult = await _isCardioExerciseReferenced(
              id,
              SingleErrorTypes.operationFailure,
              txn,
            );
            if (referencedResult.isErr()) {
              return err(referencedResult.error);
            }
            isCardioUnitLocked = referencedResult.value;
            if (isCardioUnitLocked &&
                (existingCardio.unitType != nextCardio.unitType ||
                    existingCardio.unit.trim() != nextCardio.unit)) {
              _logger.info(
                "Rejected cardio unit change for referenced exercise id: $id "
                "from (${existingCardio.unitType.value}, ${existingCardio.unit}) "
                "to (${nextCardio.unitType.value}, ${nextCardio.unit})",
              );
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Cardio unit and unit type cannot be changed while used in workouts, workout history, cardio goals, or cardio records',
                ),
              );
            }
        }

        final equipmentsResult = await _loadValidatedEquipments(
          input.equipmentIds,
          txn,
        );
        if (equipmentsResult.isErr()) return err(equipmentsResult.error);
        final equipments = equipmentsResult.value;

        final int now = DateUtilities.getNowUtcUnix();
        final Exercise updatedExercise = exercise.copyWith(
          name: input.name,
          description: input.description,
          picture: input.picture,
          video: input.video,
          isFavorite: input.isFavorite,
          difficulty: input.difficulty,
          updatedAt: now,
        );

        await _exerciseDao.update(updatedExercise, txn);
        switch (normalizedDetails) {
          case final StrengthExerciseDetails nextStrength:
            await _strengthExerciseDao.update(
              existingStrength!.copyWith(
                muscleGroup: nextStrength.muscleGroup,
                muscles: nextStrength.muscles,
                weightProgress: nextStrength.weightProgress,
                updatedAt: now,
              ),
              txn,
            );
          case final CardioExerciseDetails nextCardio:
            await _cardioExerciseDao.update(
              existingCardio!.copyWith(
                defaultMode: nextCardio.defaultMode,
                unitType: nextCardio.unitType,
                unit: nextCardio.unit,
                updatedAt: now,
              ),
              txn,
            );
        }

        await _exerciseEquipmentJoinDao.deleteAllByPk1(id, txn);
        final linksResult = await _insertEquipmentLinks(
          id,
          input.equipmentIds,
          txn,
          failureDescription: 'Failed to update exercise',
        );
        if (linksResult.isErr()) return err(linksResult.error);
        if (draftScope != null && draftScope.isNotEmpty) {
          consumedDraftPayload = await _editorDraftDao.deleteReturningPayload(
            draftScope,
            txn,
          );
        }

        _logger.info("Updated exercise with id: $id");
        return ok(
          ExerciseDto.fromModel(
            updatedExercise,
            details: normalizedDetails,
            equipments: equipments
                .map((e) => EquipmentDto.fromModel(e))
                .toList(),
            isCardioUnitLocked: isCardioUnitLocked,
          ),
        );
      },
    );
    if (result.isOk()) {
      await _pictureFileManager.cleanupReplacedOrDeleted(
        previousPicture,
        newPicture: input.picture.value,
      );
      if (consumedDraftPayload != null) {
        await _pictureFileManager.cleanupDraftPayloadPictures(
          consumedDraftPayload,
          newPicture: input.picture.value,
          alreadyCleanedPicture: previousPicture,
        );
      }
    }
    return result;
  }

  Future<Result<ExerciseDto, ServiceError<SingleErrorTypes>>>
  updateExerciseFavorite(int id, bool isFavorite) async {
    _logger.info("Updating exercise favorite with id: $id");
    return runResultTransaction(
      dao: _exerciseDao,
      logger: _logger,
      failureType: SingleErrorTypes.operationFailure,
      failureDescription: 'Failed to update exercise favorite',
      logMessage: 'Failed to update exercise favorite with id: $id',
      action: (txn) async {
        final Exercise? exercise = await _exerciseDao.selectOne(id, txn);
        if (exercise == null) {
          _logger.info("Exercise with id: $id not found");
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise not found',
            ),
          );
        }

        final Exercise updatedExercise = exercise.copyWith(
          isFavorite: isFavorite,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _exerciseDao.update(updatedExercise, txn);
        return _hydrateFullExerciseDto(updatedExercise, txn);
      },
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteExercise(
    int id,
  ) async {
    _logger.info("Deleting exercise with id: $id");

    final txResult =
        await runResultTransaction<
          ({PictureData? picture, String? draftPayload}),
          SingleErrorTypes
        >(
          dao: _exerciseDao,
          logger: _logger,
          failureType: SingleErrorTypes.operationFailure,
          failureDescription: 'Failed to delete exercise',
          logMessage: 'Failed to delete exercise with id: $id',
          action: (txn) async {
            final existing = await _exerciseDao.selectOne(id, txn);
            final bool deleted = await _exerciseDao.deleteOne(id, txn);
            if (!deleted) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Exercise not found',
                ),
              );
            }

            final deletedDraftPayload = await _editorDraftDao
                .deleteReturningPayload('exercise:edit:$id', txn);
            return ok((
              picture: existing?.picture,
              draftPayload: deletedDraftPayload,
            ));
          },
        );
    if (txResult.isErr()) return err(txResult.error);

    await _pictureFileManager.cleanupReplacedOrDeleted(txResult.value.picture);
    await _pictureFileManager.cleanupDraftPayloadPictures(
      txResult.value.draftPayload,
      alreadyCleanedPicture: txResult.value.picture,
    );
    _logger.info("Exercise with id: $id deleted successfully");
    return ok(null);
  }

  Future<Result<PaginatedDto<EquipmentDto>, ServiceError<OperationErrorTypes>>>
  getEquipments({
    String? name,
    EquipmentRarity? rarity,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting equipments');
    final WhereBuilder query = WhereBuilder();

    final trimmedName = name?.trim();
    if (trimmedName != null && trimmedName.isNotEmpty) {
      query.and(EquipmentColumns.name.like, '%$trimmedName%');
    }
    if (rarity != null) {
      query.and(EquipmentColumns.rarity.equal, rarity.value);
    }
    if (isFavorite) {
      query.and(EquipmentColumns.isFavorite.equal, 1);
    }
    if (createdBy != null) {
      query.and(EquipmentColumns.createdBy.equal, createdBy.value);
    }

    final pageRequestResult = validatePageRequest(
      limit: limit,
      offset: offset,
      invalidInputType: OperationErrorTypes.invalidInput,
    );
    if (pageRequestResult.isErr()) return err(pageRequestResult.error);

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _equipmentDao,
        pagination: pageRequestResult.value,
        where: query.where,
        whereArgs: query.args,
        orderBy: [EquipmentColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kFlatModelIsolateThreshold,
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (equipments, total) = pageResult.value;
      _logger.info('Got ${equipments.length} equipments');
      return ok(
        PaginatedDto.mapData<EquipmentDto, Equipment>(
          data: equipments,
          mapper: (equipment) => EquipmentDto.fromModel(equipment),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe("Failed to get equipments", e.toString());
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get equipments',
        ),
      );
    }
  }

  Future<Result<List<EquipmentDto>, ServiceError<OperationErrorTypes>>>
  getAllEquipments() async {
    _logger.info('Getting all equipments');
    try {
      final List<Equipment> equipments = await _equipmentDao.selectMany(
        orderBy: [EquipmentColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kFlatModelIsolateThreshold,
      );
      _logger.info('Got ${equipments.length} equipments');
      return ok(
        equipments
            .map((equipment) => EquipmentDto.fromModel(equipment))
            .toList(),
      );
    } catch (e) {
      _logger.severe("Failed to get all equipments", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get all equipments',
        ),
      );
    }
  }

  Future<Result<EquipmentDto, ServiceError<SingleErrorTypes>>> getEquipment(
    int id,
  ) async {
    _logger.info('Getting equipment with id $id');

    try {
      final Equipment? equipment = await _equipmentDao.selectOne(id);
      if (equipment == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Equipment not found',
          ),
        );
      }

      _logger.info('Got equipment with id $id');
      return ok(EquipmentDto.fromModel(equipment));
    } catch (e) {
      _logger.severe("Failed to get equipment with id $id", e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get equipment',
        ),
      );
    }
  }

  Future<Result<EquipmentDto, ServiceError<OperationErrorTypes>>>
  createEquipment(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    _logger.info('Creating equipment with name ${input.name}');
    final Equipment equipment = Equipment.create(
      name: input.name,
      picture: input.picture.value,
      rarity: input.rarity,
      isFavorite: input.isFavorite,
      createdBy: createdBy,
    );

    try {
      final int id = await _equipmentDao.insert(equipment);
      return ok(EquipmentDto.fromModel(equipment.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe("Failed to create equipment with name ${input.name}", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create equipment',
        ),
      );
    }
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>>
  countEquipments() async {
    _logger.info('Counting equipments');
    try {
      final int count = await _equipmentDao.count();
      _logger.info('Counted $count equipments');
      return ok(count);
    } catch (e) {
      _logger.severe("Failed to count equipments", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to count equipments',
        ),
      );
    }
  }

  Future<Result<List<EquipmentDto>, ServiceError<OperationErrorTypes>>>
  createEquipmentItems(
    List<EquipmentInput> inputs, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) async {
    _logger.info(() => 'Creating ${inputs.length} equipments...');
    try {
      Future<Result<List<EquipmentDto>, ServiceError<OperationErrorTypes>>>
      create(Transaction txn) async {
        if (inputs.isEmpty) return ok(const []);
        final models = [
          for (final input in inputs)
            Equipment.create(
              name: input.name,
              picture: input.picture.value,
              isFavorite: input.isFavorite,
              rarity: input.rarity,
              createdBy: createdBy,
            ),
        ];
        if (inputs.map((e) => e.name).toSet().length == inputs.length) {
          const sp = 'mft_eq_fast';
          await txn.execute('SAVEPOINT $sp');
          List<int>? insertedIds;
          try {
            insertedIds = await _equipmentDao.insertManyReturningIds(
              models,
              txn,
            );
          } on StateError {
            // Duplicate name existed in DB: roll back and fall back to ignore semantics.
            await txn.execute('ROLLBACK TO SAVEPOINT $sp');
            await txn.execute('RELEASE SAVEPOINT $sp');
          } catch (_) {
            try {
              await txn.execute('ROLLBACK TO SAVEPOINT $sp');
            } catch (_) {}
            try {
              await txn.execute('RELEASE SAVEPOINT $sp');
            } catch (_) {}
            rethrow;
          }
          if (insertedIds != null) {
            await txn.execute('RELEASE SAVEPOINT $sp');
            return ok([
              for (int i = 0; i < models.length; i++)
                EquipmentDto.fromModel(
                  models[i].copyWith(id: Nullable(insertedIds[i])),
                ),
            ]);
          }
        }

        final existingResult = await selectManyInChunks(
          failureType: OperationErrorTypes.operationFailure,
          dao: _equipmentDao,
          column: EquipmentColumns.name,
          values: [for (final model in models) model.name],
          trx: txn,
        );
        if (existingResult.isErr()) return err(existingResult.error);

        final byName = <String, Equipment>{
          for (final row in existingResult.value) row.name: row,
        };
        final missingModels = <Equipment>[];
        final pendingNames = <String>{};
        for (final model in models) {
          if (!byName.containsKey(model.name) && pendingNames.add(model.name)) {
            missingModels.add(model);
          }
        }
        if (missingModels.isNotEmpty) {
          final insertedIds = await _equipmentDao.insertManyReturningIds(
            missingModels,
            txn,
          );
          for (int i = 0; i < missingModels.length; i++) {
            final inserted = missingModels[i].copyWith(
              id: Nullable(insertedIds[i]),
            );
            byName[inserted.name] = inserted;
          }
        }

        final equipments = <EquipmentDto>[];
        for (final model in models) {
          final resolved = byName[model.name];
          if (resolved == null || resolved.id == null) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description: 'Failed to resolve existing equipment',
              ),
            );
          }
          equipments.add(EquipmentDto.fromModel(resolved));
        }
        return ok(equipments);
      }

      final result = await runInTransactionOrSavepoint(
        dao: _equipmentDao,
        savepoint: 'mft_create_equipments',
        transaction: transaction,
        action: create,
      );
      if (result.isOk()) {
        _logger.info('Created ${result.value.length} equipments');
      }
      return result;
    } catch (e) {
      _logger.severe("Failed to create equipments", e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create equipments',
        ),
      );
    }
  }

  Future<Result<List<EquipmentDto>, ServiceError<OperationErrorTypes>>>
  createEquipments(
    List<String> names, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) => createEquipmentItems(
    [for (final name in names) EquipmentInput(name: name)],
    createdBy: createdBy,
    transaction: transaction,
  );

  Future<Result<Map<String, EquipmentDto>, ServiceError<OperationErrorTypes>>>
  getEquipmentsByNames(Set<String> names, {Transaction? transaction}) async {
    if (names.isEmpty) return ok(const {});
    try {
      final result = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _equipmentDao,
        column: EquipmentColumns.name,
        values: names,
        trx: transaction,
      );
      if (result.isErr()) return err(result.error);
      return ok({
        for (final equipment in result.value)
          equipment.name: EquipmentDto.fromModel(equipment),
      });
    } catch (e, st) {
      _logger.severe('Failed to load equipments by names', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load equipments',
        ),
      );
    }
  }

  Future<Result<Map<String, ExerciseDto>, ServiceError<OperationErrorTypes>>>
  getExercisesByNames(Set<String> names, {Transaction? transaction}) async {
    if (names.isEmpty) return ok(const {});
    try {
      final result = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _exerciseDao,
        column: ExerciseColumns.name,
        values: names,
        trx: transaction,
      );
      if (result.isErr()) return err(result.error);
      final hydrated = await hydrateExerciseDtoMap(
        failureType: OperationErrorTypes.operationFailure,
        exercises: result.value,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        trx: transaction,
      );
      if (hydrated.isErr()) return err(hydrated.error);
      return ok({
        for (final exercise in hydrated.value.values) exercise.name: exercise,
      });
    } catch (e, st) {
      _logger.severe('Failed to load exercises by names', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load exercises',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteEquipment(
    int id,
  ) async {
    _logger.info('Deleting equipment with id: $id');
    try {
      final existing = await _equipmentDao.selectOne(id);
      final deleted = await _equipmentDao.deleteOne(id);
      if (!deleted) {
        _logger.info('Equipment with id: $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Equipment not found',
          ),
        );
      }

      await _pictureFileManager.cleanupReplacedOrDeleted(existing?.picture);
      _logger.info('Deleted equipment with id: $id');
      return ok(null);
    } catch (e) {
      _logger.severe("Failed to delete equipment with id: $id", e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete equipment',
        ),
      );
    }
  }

  Future<Result<EquipmentDto, ServiceError<SingleErrorTypes>>> updateEquipment(
    int id,
    EquipmentInput input,
  ) async {
    _logger.info('Updating equipment with id: $id');
    try {
      final Equipment? equipment = await _equipmentDao.selectOne(id);
      if (equipment == null) {
        _logger.info('Equipment with id: $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Equipment not found',
          ),
        );
      }

      final Equipment updatedEquipment = equipment.copyWith(
        name: input.name,
        picture: input.picture,
        rarity: input.rarity,
        isFavorite: input.isFavorite,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _equipmentDao.update(updatedEquipment);
      await _pictureFileManager.cleanupReplacedOrDeleted(
        equipment.picture,
        newPicture: updatedEquipment.picture,
      );
      _logger.info('Updated equipment with id: $id');
      return ok(EquipmentDto.fromModel(updatedEquipment));
    } catch (e) {
      _logger.severe("Failed to update equipment with id: $id", e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update equipment',
        ),
      );
    }
  }

  Future<Result<EquipmentDto, ServiceError<SingleErrorTypes>>>
  updateEquipmentFavorite(int id, bool isFavorite) async {
    _logger.info('Updating equipment favorite with id: $id');
    try {
      return await _equipmentDao.startTransaction<
        Result<EquipmentDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final Equipment? equipment = await _equipmentDao.selectOne(id, txn);
        if (equipment == null) {
          _logger.info('Equipment with id: $id not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Equipment not found',
            ),
          );
        }

        final Equipment updatedEquipment = equipment.copyWith(
          isFavorite: isFavorite,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _equipmentDao.update(updatedEquipment, txn);
        return ok(EquipmentDto.fromModel(updatedEquipment));
      });
    } catch (e) {
      _logger.severe('Failed to update equipment favorite with id: $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update equipment favorite',
        ),
      );
    }
  }

  Future<Result<List<ExerciseDto>, ServiceError<SingleErrorTypes>>>
  getExercisesByEquipmentId(int equipmentId) async {
    _logger.info('Getting exercises for equipment with id: $equipmentId');
    try {
      final Equipment? equipment = await _equipmentDao.selectOne(equipmentId);
      if (equipment == null) {
        _logger.info('Equipment with id: $equipmentId not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Equipment with id: $equipmentId not found',
          ),
        );
      }

      final List<Exercise> exercises = await _exerciseEquipmentJoinDao
          .selectReverseJoined(equipmentId, [
            ExerciseColumns.name.orderCaseInsensitiveAsc,
          ]);
      final hydratedResult = await hydrateExerciseDtos(
        failureType: SingleErrorTypes.operationFailure,
        exercises: exercises,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (hydratedResult.isErr()) return err(hydratedResult.error);
      _logger.info(
        'Got ${exercises.length} exercises for equipment with id: $equipmentId',
      );
      return ok(hydratedResult.value);
    } catch (e) {
      _logger.severe(
        "Failed to get exercises for equipment with id: $equipmentId",
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get exercises for equipment',
        ),
      );
    }
  }
}
