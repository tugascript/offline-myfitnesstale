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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_plan_day_model.dart';
import '../../models/sqlite/workout_plan_model.dart';
import '../../models/sqlite/workout_plan_week_model.dart';
import '../../models/sqlite/workout_plan_workout_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart' show Dao;
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import '../workouts/dtos/workout_dto.dart';
import './dtos/workout_plan_day_dto.dart';
import './dtos/workout_plan_dto.dart';
import './dtos/workout_plan_week_dto.dart';
import './dtos/workout_plan_workout_dto.dart';
import './inputs/week_workout_input.dart';
import './inputs/workout_plan_day_batch_create_input.dart';
import './inputs/workout_plan_input.dart';
import './inputs/workout_plan_registration_input.dart';
import './inputs/workout_plan_week_batch_create_input.dart';
import './inputs/workout_plan_week_input.dart';
import './inputs/workout_plan_workout_input.dart';
import './utils/workout_plan_schedule_utils.dart';

final class WorkoutPlanRepository implements Repository {
  final Dao<WorkoutPlan> _workoutPlanDao;
  final Dao<WorkoutPlanWeek> _weekDao;
  final Dao<WorkoutPlanDay> _dayDao;
  final Dao<WorkoutPlanWorkout> _planWorkoutDao;
  final Dao<Workout> _workoutDao;

  final Logger _logger = Logger('Workout Plan Repository');

  WorkoutPlanRepository({
    required this._workoutPlanDao,
    required this._weekDao,
    required this._dayDao,
    required this._planWorkoutDao,
    required this._workoutDao,
  });

  factory WorkoutPlanRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return WorkoutPlanRepository(
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: helper,
        tableName: WorkoutPlan.table,
        fromMap: WorkoutPlan.fromMap,
      ),
      weekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeek.table,
        fromMap: WorkoutPlanWeek.fromMap,
      ),
      dayDao: Dao<WorkoutPlanDay>(
        databaseHelper: helper,
        tableName: WorkoutPlanDay.table,
        fromMap: WorkoutPlanDay.fromMap,
      ),
      planWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: WorkoutPlanWorkout.fromMap,
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
    );
  }

  Future<
    Result<
      PaginatedDto<WorkoutPlanDto, WorkoutPlan>,
      ServiceError<OperationErrorTypes>
    >
  >
  getWorkoutPlans({
    String? name,
    Difficulty? difficulty,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting workout plans');
    final WhereBuilder query = WhereBuilder();

    if (name != null && name.isNotEmpty) {
      query.and(WorkoutPlanColumns.name.like, '%$name%');
    }

    if (difficulty != null) {
      query.and(WorkoutPlanColumns.difficulty.equal, difficulty.value);
    }

    if (isFavorite) {
      query.and(WorkoutPlanColumns.isFavorite.equal, 1);
    }

    if (createdBy != null) {
      query.and(WorkoutPlanColumns.createdBy.equal, createdBy.value);
    }

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _workoutPlanDao,
        limit: limit,
        offset: offset,
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutPlanColumns.name.orderCaseInsensitiveAsc],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (List<WorkoutPlan> plans, int total) = pageResult.value;
      _logger.info('Got ${plans.length} workout plans');
      return ok(
        PaginatedDto<WorkoutPlanDto, WorkoutPlan>.mapData(
          data: plans,
          mapper: WorkoutPlanDto.fromModel,
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get workout plans', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get workout plans',
        ),
      );
    }
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>> countWorkoutPlans({
    CreatedBy? createdBy,
  }) async {
    final query = WhereBuilder();
    if (createdBy != null) {
      query.and(WorkoutPlanColumns.createdBy.equal, createdBy.value);
    }

    try {
      final total = await _workoutPlanDao.count(
        where: query.where,
        whereArgs: query.args,
      );
      return ok(total);
    } catch (e) {
      _logger.severe('Failed to count workout plans', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to count workout plans',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>> getWorkoutPlan(
    int id, {
    int? planVersion,
  }) async {
    _logger.info('Getting workout plan with id $id');
    try {
      final WorkoutPlan? plan = await _workoutPlanDao.selectOne(id);
      if (plan == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan with id $id not found',
          ),
        );
      }
      final int resolvedPlanVersion = planVersion ?? plan.version;
      final weekWhere = WhereBuilder()
        ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, plan.id)
        ..and(WorkoutPlanWeekColumns.planVersion.equal, resolvedPlanVersion);
      final dayWhere = WhereBuilder()
        ..and(WorkoutPlanDayColumns.workoutPlanId.equal, plan.id)
        ..and(WorkoutPlanDayColumns.planVersion.equal, resolvedPlanVersion);
      final planWorkoutWhere = WhereBuilder()
        ..and(WorkoutPlanWorkoutColumns.workoutPlanId.equal, plan.id)
        ..and(WorkoutPlanWorkoutColumns.planVersion.equal, resolvedPlanVersion);

      final treeResults = await Future.wait([
        _weekDao.selectMany(
          where: weekWhere.where,
          whereArgs: weekWhere.args,
          orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
        ),
        _dayDao.selectMany(
          where: dayWhere.where,
          whereArgs: dayWhere.args,
          orderBy: [
            WorkoutPlanDayColumns.workoutPlanWeekId.orderAsc,
            WorkoutPlanDayColumns.day.orderAsc,
          ],
        ),
        _planWorkoutDao.selectMany(
          where: planWorkoutWhere.where,
          whereArgs: planWorkoutWhere.args,
          orderBy: [
            WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
            WorkoutPlanWorkoutColumns.position.orderAsc,
          ],
        ),
      ]);

      final List<WorkoutPlanWeek> weeks =
          treeResults[0] as List<WorkoutPlanWeek>;
      final List<WorkoutPlanDay> days = treeResults[1] as List<WorkoutPlanDay>;
      final List<WorkoutPlanWorkout> planWorkouts =
          treeResults[2] as List<WorkoutPlanWorkout>;
      final ({int totalWeeks, int totalDays, int totalWorkouts})?
      versionTotals = resolvedPlanVersion == plan.version
          ? null
          : WorkoutPlanScheduleUtils.computeVersionRequiredTotals(
              weeks: weeks,
              days: days,
              planWorkouts: planWorkouts,
            );

      WorkoutPlanDto buildPlanDto([List<WorkoutPlanWeekDto>? weekDtos]) {
        final dto = WorkoutPlanDto.fromModel(plan, weeks: weekDtos);
        if (versionTotals == null) {
          return dto;
        }
        return dto.copyWith(
          currentVersion: resolvedPlanVersion,
          totalWeeks: versionTotals.totalWeeks,
          totalDays: versionTotals.totalDays,
          totalWorkouts: versionTotals.totalWorkouts,
        );
      }

      if (weeks.isEmpty) {
        _logger.info('No weeks found, got workout plan with id $id');
        return ok(buildPlanDto());
      }

      final weekDtosResult = await _buildPlanWeekDtos(
        weeks: weeks,
        days: days,
        planWorkouts: planWorkouts,
      );
      if (weekDtosResult.isErr()) {
        return err(weekDtosResult.error);
      }

      _logger.info('Got workout plan with id $id with all data');
      return ok(buildPlanDto(weekDtosResult.value));
    } catch (e) {
      _logger.severe('Failed to get workout plan with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout plan with error: ${e.toString()}',
        ),
      );
    }
  }

  List<WorkoutPlanDayDto> _addRestDays(
    WorkoutPlanWeekScheduleMode scheduleMode,
    List<WorkoutPlanDayDto> days,
  ) {
    return WorkoutPlanScheduleUtils.addRestDays(scheduleMode, days);
  }

  Future<Result<WorkoutPlanDto, ServiceError<OperationErrorTypes>>>
  createWorkoutPlan(WorkoutPlanInput input) async {
    _logger.info('Creating workout plan with name ${input.name}');
    try {
      final WorkoutPlan plan = WorkoutPlan.create(
        name: input.name,
        totalWeeks: input.totalWeeks,
        difficulty: input.difficulty,
        scheduleType: input.scheduleType,
        isFavorite: input.isFavorite,
        description: input.description.value,
        picture: input.picture.value,
        video: input.video.value,
      );
      final int id = await _workoutPlanDao.insert(plan);
      _logger.info('Created workout plan with id $id');
      return ok(WorkoutPlanDto.fromModel(plan.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan with name ${input.name}',
        e,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout plan',
        ),
      );
    }
  }

  Future<
    Result<({WorkoutPlan plan, bool isNew}), ServiceError<SingleErrorTypes>>
  >
  _resolvePlanForVersion(
    Transaction txn, {
    required int workoutPlanId,
    required WorkoutPlanInput? creation,
    int totalWeeks = 0,
    int totalDays = 0,
    int totalWorkouts = 0,
  }) async {
    if (creation != null && workoutPlanId == 0) {
      final model = WorkoutPlan.create(
        name: creation.name,
        totalWeeks: totalWeeks,
        totalDays: totalDays,
        totalWorkouts: totalWorkouts,
        difficulty: creation.difficulty,
        scheduleType: creation.scheduleType,
        isFavorite: creation.isFavorite,
        description: creation.description.value,
        picture: creation.picture.value,
        video: creation.video.value,
      );
      final insertedId = await _workoutPlanDao.insert(model, txn);
      if (insertedId <= 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'A workout plan with this name already exists',
          ),
        );
      }
      return ok((plan: model.copyWith(id: Nullable(insertedId)), isNew: true));
    }

    final plan = await _workoutPlanDao.selectOne(workoutPlanId, txn);
    if (plan == null) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.notFound,
          description: 'Workout plan not found',
        ),
      );
    }

    if (creation != null && creation.name != plan.name) {
      final duplicateWhere = WhereBuilder()
        ..and(WorkoutPlanColumns.name.equal, creation.name)
        ..and(WorkoutPlanColumns.id.notEqual, workoutPlanId);
      final duplicateCount = await _workoutPlanDao.count(
        where: duplicateWhere.where,
        whereArgs: duplicateWhere.args,
        trx: txn,
      );
      if (duplicateCount > 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'A workout plan with this name already exists',
          ),
        );
      }
    }

    if (creation != null && creation.scheduleType != plan.scheduleType) {
      final count = await _weekDao.count(
        where: WorkoutPlanWeekColumns.workoutPlanId.equal,
        whereArgs: [workoutPlanId],
        trx: txn,
      );
      if (count > 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Cannot change schedule type after weeks have been added',
          ),
        );
      }
    }

    return ok((plan: plan, isNew: false));
  }

  ({
    List<List<WorkoutPlanDayBatchCreateInput>> sortedDaysPerWeek,
    List<({int totalDays, int totalWorkouts})> templateTotalsPerWeek,
    int totalWeeks,
    int totalDays,
    int totalWorkouts,
  })
  _preparePlanWeekBlocks(
    List<WorkoutPlanWeekBatchCreateInput> sortedWeeks,
    List<WorkoutPlanWeekScheduleMode> resolvedModes,
  ) {
    final sortedDaysPerWeek = <List<WorkoutPlanDayBatchCreateInput>>[];
    final templateTotalsPerWeek = <({int totalDays, int totalWorkouts})>[];
    int totalWeeks = 0;
    int totalDays = 0;
    int totalWorkouts = 0;

    for (int wIdx = 0; wIdx < sortedWeeks.length; wIdx++) {
      final weekInput = sortedWeeks[wIdx];
      final sortedDays = List<WorkoutPlanDayBatchCreateInput>.from(
        weekInput.days,
      )..sort((a, b) => a.day.compareTo(b.day));
      sortedDaysPerWeek.add(sortedDays);

      final daySummaries = [
        for (final day in sortedDays)
          WorkoutPlanScheduleUtils.summarizeDay(
            day: day.day,
            isRestDay: day.isRestDay,
            isOptional: day.isOptional,
            workoutOptionalFlags: day.workouts.map((w) => w.isOptional),
          ),
      ];

      final (
        :templateTotals,
        :blockTotals,
      ) = WorkoutPlanScheduleUtils.computeWeekTotals(
        scheduleMode: resolvedModes[wIdx],
        startWeek: weekInput.startWeek,
        endWeek: weekInput.endWeek,
        daySummaries: daySummaries,
      );

      templateTotalsPerWeek.add(templateTotals);
      totalWeeks += weekInput.endWeek - weekInput.startWeek + 1;
      totalDays += blockTotals.totalDays;
      totalWorkouts += blockTotals.totalWorkouts;
    }

    return (
      sortedDaysPerWeek: sortedDaysPerWeek,
      templateTotalsPerWeek: templateTotalsPerWeek,
      totalWeeks: totalWeeks,
      totalDays: totalDays,
      totalWorkouts: totalWorkouts,
    );
  }

  Future<
    ({
      List<WorkoutPlanWeekDto> weeks,
      int totalWeeks,
      int totalDays,
      int totalWorkouts,
    })
  >
  _insertPlanVersionTree(
    Transaction txn, {
    required WorkoutPlan plan,
    required int workoutPlanId,
    required int targetVersion,
    required List<WorkoutPlanWeekBatchCreateInput> sortedWeeks,
    required List<WorkoutPlanWeekScheduleMode> resolvedModes,
    required Map<int, WorkoutDto> workoutMap,
    ({
      List<List<WorkoutPlanDayBatchCreateInput>> sortedDaysPerWeek,
      List<({int totalDays, int totalWorkouts})> templateTotalsPerWeek,
      int totalWeeks,
      int totalDays,
      int totalWorkouts,
    })?
    preparedBlocks,
  }) async {
    final prepared =
        preparedBlocks ?? _preparePlanWeekBlocks(sortedWeeks, resolvedModes);
    final sortedDaysPerWeek = prepared.sortedDaysPerWeek;
    final weekModels = <WorkoutPlanWeek>[
      for (int wIdx = 0; wIdx < sortedWeeks.length; wIdx++)
        WorkoutPlanWeek.create(
          workoutPlanId: workoutPlanId,
          planVersion: targetVersion,
          startWeek: sortedWeeks[wIdx].startWeek,
          endWeek: sortedWeeks[wIdx].endWeek,
          phase: sortedWeeks[wIdx].phase,
          totalDays: prepared.templateTotalsPerWeek[wIdx].totalDays,
          totalWorkouts: prepared.templateTotalsPerWeek[wIdx].totalWorkouts,
          scheduleMode: resolvedModes[wIdx],
          createdBy: plan.createdBy,
        ),
    ];

    final weekIds = await _weekDao.insertManyReturningIds(weekModels, txn);
    final hydratedWeeks = [
      for (int wIdx = 0; wIdx < weekModels.length; wIdx++)
        weekModels[wIdx].copyWith(id: Nullable(weekIds[wIdx])),
    ];

    final dayModels = <WorkoutPlanDay>[];
    final dayWeekIndices = <int>[];
    for (int wIdx = 0; wIdx < hydratedWeeks.length; wIdx++) {
      final weekId = weekIds[wIdx];
      for (final dayInput in sortedDaysPerWeek[wIdx]) {
        dayModels.add(
          WorkoutPlanDay.create(
            workoutPlanId: workoutPlanId,
            workoutPlanWeekId: weekId,
            planVersion: targetVersion,
            day: dayInput.day,
            totalWorkouts: dayInput.workouts.length,
            isRestDay: dayInput.isRestDay,
            isOptional: dayInput.isOptional,
            createdBy: plan.createdBy,
          ),
        );
        dayWeekIndices.add(wIdx);
      }
    }

    final dayIds = await _dayDao.insertManyReturningIds(dayModels, txn);
    final hydratedDays = [
      for (int dIdx = 0; dIdx < dayModels.length; dIdx++)
        dayModels[dIdx].copyWith(id: Nullable(dayIds[dIdx])),
    ];

    final planWorkoutModels = <WorkoutPlanWorkout>[];
    final planWorkoutDayIndices = <int>[];
    final planWorkoutTargetIds = <int>[];
    int flatDayCursor = 0;
    for (int wIdx = 0; wIdx < hydratedWeeks.length; wIdx++) {
      final weekId = weekIds[wIdx];
      for (final dayInput in sortedDaysPerWeek[wIdx]) {
        final dayId = dayIds[flatDayCursor];
        for (int i = 0; i < dayInput.workouts.length; i++) {
          final workoutInput = dayInput.workouts[i];
          planWorkoutModels.add(
            WorkoutPlanWorkout.create(
              position: i + 1,
              workoutPlanId: workoutPlanId,
              workoutPlanWeekId: weekId,
              workoutPlanDayId: dayId,
              planVersion: targetVersion,
              workoutId: workoutInput.workoutId,
              isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
                isDayOptional: dayInput.isOptional,
                isWorkoutOptional: workoutInput.isOptional,
              ),
              timeOfDay: workoutInput.timeOfDay,
              createdBy: plan.createdBy,
            ),
          );
          planWorkoutDayIndices.add(flatDayCursor);
          planWorkoutTargetIds.add(workoutInput.workoutId);
        }
        flatDayCursor++;
      }
    }

    final planWorkoutIds = planWorkoutModels.isEmpty
        ? const <int>[]
        : await _planWorkoutDao.insertManyReturningIds(planWorkoutModels, txn);

    final workoutsByDayIndex = <int, List<WorkoutPlanWorkoutDto>>{};
    for (int pIdx = 0; pIdx < planWorkoutModels.length; pIdx++) {
      final dayIdx = planWorkoutDayIndices[pIdx];
      final targetWorkoutId = planWorkoutTargetIds[pIdx];
      workoutsByDayIndex
          .putIfAbsent(dayIdx, () => [])
          .add(
            WorkoutPlanWorkoutDto.fromModel(
              planWorkoutModels[pIdx].copyWith(
                id: Nullable(planWorkoutIds[pIdx]),
              ),
              workout: workoutMap[targetWorkoutId],
            ),
          );
    }

    final daysByWeekIndex = <int, List<WorkoutPlanDayDto>>{};
    for (int dIdx = 0; dIdx < hydratedDays.length; dIdx++) {
      daysByWeekIndex
          .putIfAbsent(dayWeekIndices[dIdx], () => [])
          .add(
            WorkoutPlanDayDto.fromModel(
              hydratedDays[dIdx],
              planWorkouts: workoutsByDayIndex[dIdx] ?? const [],
            ),
          );
    }

    final createdWeeks = [
      for (int wIdx = 0; wIdx < hydratedWeeks.length; wIdx++)
        WorkoutPlanWeekDto.fromModel(
          hydratedWeeks[wIdx],
          days: daysByWeekIndex[wIdx] ?? const [],
        ),
    ];

    return (
      weeks: createdWeeks,
      totalWeeks: prepared.totalWeeks,
      totalDays: prepared.totalDays,
      totalWorkouts: prepared.totalWorkouts,
    );
  }

  Future<Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>>
  createWorkoutPlanVersionWithWeeks({
    WorkoutPlanInput? creation,
    required int workoutPlanId,
    required List<WorkoutPlanWeekBatchCreateInput> weeks,
  }) async {
    _logger.info(
      'Creating workout plan version with weeks for workout plan $workoutPlanId',
    );

    if (weeks.isEmpty) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'At least one week block is required',
        ),
      );
    }

    final sortedWeeks = List<WorkoutPlanWeekBatchCreateInput>.from(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    final workoutIds = sortedWeeks
        .expand((week) => week.days)
        .expand((day) => day.workouts)
        .map((workout) => workout.workoutId)
        .toSet();

    try {
      List<WorkoutPlanWeekScheduleMode>? prevalidatedModes;
      ({
        List<List<WorkoutPlanDayBatchCreateInput>> sortedDaysPerWeek,
        List<({int totalDays, int totalWorkouts})> templateTotalsPerWeek,
        int totalWeeks,
        int totalDays,
        int totalWorkouts,
      })?
      preparedBlocks;
      if (creation != null && workoutPlanId == 0) {
        final preValidation = _validateVersionWeeks(
          sortedWeeks,
          creation.scheduleType,
        );
        if (preValidation.isErr()) return err(preValidation.error);
        prevalidatedModes = preValidation.value;
        preparedBlocks = _preparePlanWeekBlocks(sortedWeeks, prevalidatedModes);
      }

      return await _workoutPlanDao.startTransaction((txn) async {
        final resolvedResult = await _resolvePlanForVersion(
          txn,
          workoutPlanId: workoutPlanId,
          creation: creation,
          totalWeeks: preparedBlocks?.totalWeeks ?? 0,
          totalDays: preparedBlocks?.totalDays ?? 0,
          totalWorkouts: preparedBlocks?.totalWorkouts ?? 0,
        );
        if (resolvedResult.isErr()) return err(resolvedResult.error);
        final (:plan, :isNew) = resolvedResult.value;
        workoutPlanId = plan.id!;

        final List<WorkoutPlanWeekScheduleMode> resolvedModes;
        if (prevalidatedModes != null) {
          resolvedModes = prevalidatedModes;
        } else {
          final validationResult = _validateVersionWeeks(
            sortedWeeks,
            creation?.scheduleType ?? plan.scheduleType,
          );
          if (validationResult.isErr()) return err(validationResult.error);
          resolvedModes = validationResult.value;
        }

        final workoutsResult = await selectManyInChunks(
          failureType: SingleErrorTypes.operationFailure,
          dao: _workoutDao,
          column: WorkoutColumns.id,
          values: workoutIds,
          trx: txn,
        );
        if (workoutsResult.isErr()) return err(workoutsResult.error);
        final workouts = workoutsResult.value;
        if (workouts.length != workoutIds.length) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Not all workouts were found',
            ),
          );
        }
        final workoutMap = <int, WorkoutDto>{
          for (final workout in workouts)
            workout.id!: WorkoutDto.fromModel(workout),
        };

        final int targetVersion;
        if (isNew) {
          targetVersion = plan.version;
        } else {
          final weekCountWhere = WhereBuilder()
            ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, workoutPlanId)
            ..and(WorkoutPlanWeekColumns.planVersion.equal, plan.version);
          final currentVersionWeekCount = await _weekDao.count(
            where: weekCountWhere.where,
            whereArgs: weekCountWhere.args,
            trx: txn,
          );
          targetVersion = currentVersionWeekCount == 0
              ? plan.version
              : plan.version + 1;
        }

        final tree = await _insertPlanVersionTree(
          txn,
          plan: plan,
          workoutPlanId: workoutPlanId,
          targetVersion: targetVersion,
          sortedWeeks: sortedWeeks,
          resolvedModes: resolvedModes,
          workoutMap: workoutMap,
          preparedBlocks: preparedBlocks,
        );

        final WorkoutPlan finalPlan;
        if (isNew && preparedBlocks != null) {
          finalPlan = plan;
        } else {
          finalPlan = plan.copyWith(
            name: creation?.name,
            difficulty: creation?.difficulty,
            isFavorite: creation?.isFavorite,
            description: creation?.description,
            picture: creation?.picture,
            video: creation?.video,
            scheduleType: creation?.scheduleType,
            version: targetVersion,
            totalWeeks: tree.totalWeeks,
            totalDays: tree.totalDays,
            totalWorkouts: tree.totalWorkouts,
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _workoutPlanDao.update(finalPlan, txn);
        }

        return ok(WorkoutPlanDto.fromModel(finalPlan, weeks: tree.weeks));
      });
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan version with weeks for workout plan $workoutPlanId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to create workout plan version with weeks: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanDto>, ServiceError<OperationErrorTypes>>>
  createWorkoutPlans(
    List<WorkoutPlanRegistrationInput> plans, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) async {
    _logger.info('Creating ${plans.length} workout plans...');

    try {
      Future<Result<List<WorkoutPlanDto>, ServiceError<OperationErrorTypes>>>
      create(Transaction txn) async {
        try {
          final List<WorkoutPlanDto> createdPlans = [];

          for (final planInput in plans) {
            int totalWeeks = 0;
            int totalWorkouts = 0;
            int totalDays = 0;
            final List<({int totalDays, int totalWorkouts})> weekTotals = [];
            final resolvedModes = <WorkoutPlanWeekScheduleMode>[];
            for (final weekInput in planInput.weeks) {
              final blockValidation = _validateWeekBlock(
                planScheduleType: planInput.scheduleType,
                requestedMode: weekInput.scheduleMode,
                startWeek: weekInput.startWeek,
                endWeek: weekInput.endWeek,
                days: weekInput.days.map(
                  (d) => (isRestDay: d.isRestDay, isOptional: d.isOptional),
                ),
                invalidInputType: OperationErrorTypes.invalidInput,
              );
              if (blockValidation.isErr()) return err(blockValidation.error);
              final effectiveScheduleMode = blockValidation.value.mode;
              resolvedModes.add(effectiveScheduleMode);

              final int weekCount = weekInput.endWeek - weekInput.startWeek + 1;
              totalWeeks += weekCount;
              final daySummaries = [
                for (final (i, dayInput) in weekInput.days.indexed)
                  WorkoutPlanScheduleUtils.summarizeDay(
                    day: i + 1,
                    isRestDay: dayInput.isRestDay,
                    isOptional: dayInput.isOptional,
                    workoutOptionalFlags: dayInput.workouts.map(
                      (w) => w.isOptional,
                    ),
                  ),
              ];
              final (
                :templateTotals,
                :blockTotals,
              ) = WorkoutPlanScheduleUtils.computeWeekTotals(
                scheduleMode: effectiveScheduleMode,
                startWeek: weekInput.startWeek,
                endWeek: weekInput.endWeek,
                daySummaries: daySummaries,
              );
              totalDays += blockTotals.totalDays;
              totalWorkouts += blockTotals.totalWorkouts;
              weekTotals.add(templateTotals);
            }

            final plan = WorkoutPlan.create(
              name: planInput.name,
              totalWeeks: totalWeeks,
              difficulty: planInput.difficulty,
              scheduleType: planInput.scheduleType,
              description: planInput.description,
              picture: planInput.picture,
              video: planInput.video,
              totalDays: totalDays,
              totalWorkouts: totalWorkouts,
              createdBy: createdBy,
            );

            final int planId = await _workoutPlanDao.insert(plan, txn);
            final List<WorkoutPlanWeekDto> createdWeeks = [];

            for (int wIdx = 0; wIdx < planInput.weeks.length; wIdx++) {
              final weekInput = planInput.weeks[wIdx];
              final weekMetric = weekTotals[wIdx];
              final effectiveScheduleMode = resolvedModes[wIdx];
              final week = WorkoutPlanWeek.create(
                workoutPlanId: planId,
                planVersion: plan.version,
                startWeek: weekInput.startWeek,
                endWeek: weekInput.endWeek,
                phase: weekInput.phase,
                totalDays: weekMetric.totalDays,
                totalWorkouts: weekMetric.totalWorkouts,
                scheduleMode: effectiveScheduleMode,
                createdBy: createdBy,
              );

              final int weekId = await _weekDao.insert(week, txn);
              final List<WorkoutPlanDayDto> createdDays = [];

              for (int i = 0; i < weekInput.days.length; i++) {
                final dayInput = weekInput.days[i];
                final day = WorkoutPlanDay.create(
                  workoutPlanId: planId,
                  workoutPlanWeekId: weekId,
                  planVersion: plan.version,
                  day: i + 1,
                  createdBy: createdBy,
                  totalWorkouts: dayInput.workouts.length,
                  isRestDay: dayInput.isRestDay,
                  isOptional: dayInput.isOptional,
                );

                final int dayId = await _dayDao.insert(day, txn);
                final List<WorkoutPlanWorkoutDto> createdWorkouts = [];

                for (int j = 0; j < dayInput.workouts.length; j++) {
                  final workoutInput = dayInput.workouts[j];
                  final workout = WorkoutPlanWorkout.create(
                    position: j + 1,
                    workoutPlanId: planId,
                    workoutPlanWeekId: weekId,
                    workoutPlanDayId: dayId,
                    planVersion: plan.version,
                    workoutId: workoutInput.workout.id,
                    isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
                      isDayOptional: dayInput.isOptional,
                      isWorkoutOptional: workoutInput.isOptional,
                    ),
                    timeOfDay: workoutInput.timeOfDay,
                    createdBy: createdBy,
                  );

                  final int planWorkoutId = await _planWorkoutDao.insert(
                    workout,
                    txn,
                  );

                  createdWorkouts.add(
                    WorkoutPlanWorkoutDto.fromModel(
                      workout.copyWith(id: Nullable(planWorkoutId)),
                      workout: workoutInput.workout,
                    ),
                  );
                }

                createdDays.add(
                  WorkoutPlanDayDto.fromModel(
                    day.copyWith(id: Nullable(dayId)),
                    planWorkouts: createdWorkouts,
                  ),
                );
              }

              createdWeeks.add(
                WorkoutPlanWeekDto.fromModel(
                  week.copyWith(id: Nullable(weekId)),
                  days: createdDays,
                ),
              );
            }

            createdPlans.add(
              WorkoutPlanDto.fromModel(
                plan.copyWith(id: Nullable(planId)),
                weeks: createdWeeks,
              ),
            );
          }

          return ok(createdPlans);
        } catch (e) {
          _logger.severe('Failed to create workout plans', e);
          return err(
            ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Failed to create workout plans with error: ${e.toString()}',
            ),
          );
        }
      }

      final result = transaction != null
          ? await create(transaction)
          : await _workoutPlanDao.startTransaction((txn) async {
              final result = await create(txn);
              // A partial batch must roll back before returning its error.
              if (result.isErr()) throw result.error;
              return result;
            });
      if (result.isErr()) return err(result.error);
      final createdPlans = result.value;

      _logger.info('Created ${createdPlans.length} workout plans');
      return ok(createdPlans);
    } on ServiceError<OperationErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Failed to create workout plans', e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Failed to create workout plans with error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlan(int id, WorkoutPlanInput input) async {
    _logger.info('Updating workout plan with id $id');
    try {
      return await _workoutPlanDao.startTransaction((txn) async {
        final WorkoutPlan? plan = await _workoutPlanDao.selectOne(id, txn);
        if (plan == null) {
          _logger.info('Workout plan with id $id not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan not found',
            ),
          );
        }

        if (input.scheduleType != plan.scheduleType) {
          final existingWeeksCount = await _weekDao.count(
            where: WorkoutPlanWeekColumns.workoutPlanId.equal,
            whereArgs: [id],
            trx: txn,
          );
          if (existingWeeksCount > 0) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description:
                    'Cannot change schedule type after weeks have been added',
              ),
            );
          }
        }

        final WorkoutPlan updatedPlan = plan.copyWith(
          name: input.name,
          totalWeeks: input.totalWeeks,
          difficulty: input.difficulty,
          scheduleType: input.scheduleType,
          description: input.description,
          picture: input.picture,
          video: input.video,
          isFavorite: input.isFavorite,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutPlanDao.update(updatedPlan, txn);
        _logger.info('Updated workout plan with id $id');
        return ok(WorkoutPlanDto.fromModel(updatedPlan));
      });
    } catch (e) {
      _logger.severe('Failed to update workout plan with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout plan',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlanFavorite(int id, bool isFavorite) async {
    _logger.info('Updating workout plan favorite with id $id');
    try {
      return await _workoutPlanDao.startTransaction<
        Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final WorkoutPlan? plan = await _workoutPlanDao.selectOne(id, txn);
        if (plan == null) {
          _logger.info('Workout plan with id $id not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan not found',
            ),
          );
        }

        final WorkoutPlan updatedPlan = plan.copyWith(
          isFavorite: isFavorite,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutPlanDao.update(updatedPlan, txn);
        _logger.info('Updated workout plan favorite with id $id');
        return ok(WorkoutPlanDto.fromModel(updatedPlan));
      });
    } catch (e) {
      _logger.severe('Failed to update workout plan favorite with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout plan',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutPlan(
    int id,
  ) async {
    _logger.info('Deleting workout plan with id $id');
    try {
      final bool deleted = await _workoutPlanDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan not found',
          ),
        );
      }
      _logger.info('Deleted workout plan with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete workout plan with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout plan',
        ),
      );
    }
  }

  static const _duplicatePlanFailure = ServiceError(
    type: SingleErrorTypes.operationFailure,
    description: 'Failed to duplicate workout plan',
  );

  Future<Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>>
  duplicateWorkoutPlan(int id, {String? name}) async {
    _logger.info('Duplicating workout plan with id $id');
    try {
      return await _workoutPlanDao.startTransaction<
        Result<WorkoutPlanDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final WorkoutPlan? source = await _workoutPlanDao.selectOne(id, txn);
        if (source == null) {
          _logger.warning('Workout plan with id $id not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan not found',
            ),
          );
        }

        final nameResult = await resolveDuplicateName(
          dao: _workoutPlanDao,
          nameColumn: WorkoutPlanColumns.name,
          sourceName: source.name,
          entityLabel: 'workout plan',
          requestedName: name,
          trx: txn,
        );
        if (nameResult.isErr()) return err(nameResult.error);

        final duplicatedPlan = WorkoutPlan.create(
          name: nameResult.value,
          description: source.description,
          picture: source.picture,
          video: source.video,
          difficulty: source.difficulty,
          scheduleType: source.scheduleType,
          totalWeeks: source.totalWeeks,
          totalDays: source.totalDays,
          totalWorkouts: source.totalWorkouts,
          version: 1,
          isFavorite: false,
          createdBy: CreatedBy.user,
        );
        final int newPlanId = await _workoutPlanDao.insert(duplicatedPlan, txn);
        if (newPlanId <= 0) return err(_duplicatePlanFailure);
        final createdPlanModel = duplicatedPlan.copyWith(
          id: Nullable(newPlanId),
        );

        final scheduleResult = await _duplicatePlanSchedule(
          sourcePlanId: id,
          sourceVersion: source.version,
          targetPlanId: newPlanId,
          txn: txn,
        );
        if (scheduleResult.isErr()) return err(scheduleResult.error);

        final schedule = scheduleResult.value;
        if (schedule.weeks.isEmpty) {
          return ok(WorkoutPlanDto.fromModel(createdPlanModel));
        }

        final weekDtosResult = await _buildPlanWeekDtos(
          weeks: schedule.weeks,
          days: schedule.days,
          planWorkouts: schedule.planWorkouts,
          txn: txn,
        );
        if (weekDtosResult.isErr()) return err(weekDtosResult.error);

        return ok(
          WorkoutPlanDto.fromModel(
            createdPlanModel,
            weeks: weekDtosResult.value,
          ),
        );
      });
    } catch (e, stackTrace) {
      _logger.severe(
        'Failed to duplicate workout plan with id $id',
        e,
        stackTrace,
      );
      return err(_duplicatePlanFailure);
    }
  }

  Future<
    Result<
      ({
        List<WorkoutPlanWeek> weeks,
        List<WorkoutPlanDay> days,
        List<WorkoutPlanWorkout> planWorkouts,
      }),
      ServiceError<SingleErrorTypes>
    >
  >
  _duplicatePlanSchedule({
    required int sourcePlanId,
    required int sourceVersion,
    required int targetPlanId,
    required Transaction txn,
  }) async {
    try {
      final weekWhere = WhereBuilder()
        ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, sourcePlanId)
        ..and(WorkoutPlanWeekColumns.planVersion.equal, sourceVersion);
      final sourceWeeks = await _weekDao.selectMany(
        where: weekWhere.where,
        whereArgs: weekWhere.args,
        orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
        trx: txn,
      );
      if (sourceWeeks.isEmpty) {
        return ok((weeks: const [], days: const [], planWorkouts: const []));
      }

      final newWeeks = sourceWeeks
          .map(
            (week) => WorkoutPlanWeek.create(
              workoutPlanId: targetPlanId,
              planVersion: 1,
              startWeek: week.startWeek,
              endWeek: week.endWeek,
              phase: week.phase,
              totalDays: week.totalDays,
              totalWorkouts: week.totalWorkouts,
              scheduleMode: week.scheduleMode,
              createdBy: CreatedBy.user,
            ),
          )
          .toList(growable: false);
      final newWeekIds = await _weekDao.insertManyReturningIds(newWeeks, txn);

      final clonedWeeks = <WorkoutPlanWeek>[
        for (int i = 0; i < newWeeks.length; i++)
          newWeeks[i].copyWith(id: Nullable(newWeekIds[i])),
      ];
      final weekIdMap = <int, int>{
        for (int i = 0; i < sourceWeeks.length; i++)
          sourceWeeks[i].id!: newWeekIds[i],
      };

      final dayWhere = WhereBuilder()
        ..and(WorkoutPlanDayColumns.workoutPlanId.equal, sourcePlanId)
        ..and(WorkoutPlanDayColumns.planVersion.equal, sourceVersion);
      final sourceDays = await _dayDao.selectMany(
        where: dayWhere.where,
        whereArgs: dayWhere.args,
        orderBy: [
          WorkoutPlanDayColumns.workoutPlanWeekId.orderAsc,
          WorkoutPlanDayColumns.day.orderAsc,
        ],
        trx: txn,
      );
      if (sourceDays.isEmpty) {
        return ok((weeks: clonedWeeks, days: const [], planWorkouts: const []));
      }

      final newDays = <WorkoutPlanDay>[];
      for (final day in sourceDays) {
        final targetWeekId = weekIdMap[day.workoutPlanWeekId];
        if (targetWeekId == null) return err(_duplicatePlanFailure);
        newDays.add(
          WorkoutPlanDay.create(
            workoutPlanId: targetPlanId,
            workoutPlanWeekId: targetWeekId,
            planVersion: 1,
            day: day.day,
            totalWorkouts: day.totalWorkouts,
            isRestDay: day.isRestDay,
            isOptional: day.isOptional,
            createdBy: CreatedBy.user,
          ),
        );
      }
      final newDayIds = await _dayDao.insertManyReturningIds(newDays, txn);

      final clonedDays = <WorkoutPlanDay>[
        for (int i = 0; i < newDays.length; i++)
          newDays[i].copyWith(id: Nullable(newDayIds[i])),
      ];
      final dayIdMap = <int, ({int weekId, int dayId})>{
        for (int i = 0; i < sourceDays.length; i++)
          sourceDays[i].id!: (
            weekId: newDays[i].workoutPlanWeekId,
            dayId: newDayIds[i],
          ),
      };

      final planWorkoutWhere = WhereBuilder()
        ..and(WorkoutPlanWorkoutColumns.workoutPlanId.equal, sourcePlanId)
        ..and(WorkoutPlanWorkoutColumns.planVersion.equal, sourceVersion);
      final sourcePlanWorkouts = await _planWorkoutDao.selectMany(
        where: planWorkoutWhere.where,
        whereArgs: planWorkoutWhere.args,
        orderBy: [
          WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
          WorkoutPlanWorkoutColumns.position.orderAsc,
        ],
        trx: txn,
      );
      if (sourcePlanWorkouts.isEmpty) {
        return ok((
          weeks: clonedWeeks,
          days: clonedDays,
          planWorkouts: const [],
        ));
      }

      final newPlanWorkouts = <WorkoutPlanWorkout>[];
      for (final pw in sourcePlanWorkouts) {
        final target = dayIdMap[pw.workoutPlanDayId];
        if (target == null) return err(_duplicatePlanFailure);
        newPlanWorkouts.add(
          WorkoutPlanWorkout.create(
            position: pw.position,
            workoutPlanId: targetPlanId,
            workoutPlanWeekId: target.weekId,
            workoutPlanDayId: target.dayId,
            planVersion: 1,
            workoutId: pw.workoutId,
            isOptional: pw.isOptional,
            timeOfDay: pw.timeOfDay,
            createdBy: CreatedBy.user,
          ),
        );
      }
      final newPlanWorkoutIds = await _planWorkoutDao.insertManyReturningIds(
        newPlanWorkouts,
        txn,
      );

      final clonedPlanWorkouts = <WorkoutPlanWorkout>[
        for (int i = 0; i < newPlanWorkouts.length; i++)
          newPlanWorkouts[i].copyWith(id: Nullable(newPlanWorkoutIds[i])),
      ];

      return ok((
        weeks: clonedWeeks,
        days: clonedDays,
        planWorkouts: clonedPlanWorkouts,
      ));
    } catch (e, stackTrace) {
      _logger.severe(_duplicatePlanFailure.description, e, stackTrace);
      return err(_duplicatePlanFailure);
    }
  }

  Future<Result<List<WorkoutPlanWeekDto>, ServiceError<SingleErrorTypes>>>
  _buildPlanWeekDtos({
    required List<WorkoutPlanWeek> weeks,
    required List<WorkoutPlanDay> days,
    required List<WorkoutPlanWorkout> planWorkouts,
    Transaction? txn,
  }) async {
    if (days.isEmpty) {
      return ok(weeks.map(WorkoutPlanWeekDto.fromModel).toList());
    }

    final dayDtosResult = await _buildDayDtos(
      days,
      planWorkouts,
      missingWorkoutsMessage: 'Some workouts were not found',
      txn: txn,
    );
    if (dayDtosResult.isErr()) return err(dayDtosResult.error);

    final Map<int, List<WorkoutPlanDayDto>> daysMap = {};
    final dayDtos = dayDtosResult.value;
    for (int i = 0; i < days.length; i++) {
      daysMap.putIfAbsent(days[i].workoutPlanWeekId, () => []).add(dayDtos[i]);
    }

    return ok(
      weeks
          .map(
            (we) => WorkoutPlanWeekDto.fromModel(
              we,
              days: _addRestDays(we.scheduleMode, daysMap[we.id] ?? []),
            ),
          )
          .toList(),
    );
  }

  Future<Result<WorkoutPlanWeekDto, ServiceError<SingleErrorTypes>>>
  createWorkoutPlanWeek(int workoutPlanId, WorkoutPlanWeekInput input) async {
    _logger.info(
      'Creating workout plan week for workout plan with id $workoutPlanId',
    );
    if (input.startWeek < 1 || input.endWeek < input.startWeek) {
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Invalid week range',
        ),
      );
    }

    try {
      return await _weekDao.startTransaction((txn) async {
        final WorkoutPlan? workoutPlan = await _workoutPlanDao.selectOne(
          workoutPlanId,
          txn,
        );
        if (workoutPlan == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan with id $workoutPlanId not found',
            ),
          );
        }

        final modeResult = _resolveWeekScheduleMode(
          planScheduleType: workoutPlan.scheduleType,
          requestedMode: input.scheduleMode,
          invalidInputType: SingleErrorTypes.invalidInput,
        );
        if (modeResult.isErr()) return err(modeResult.error);
        final effectiveScheduleMode = modeResult.value;

        final WorkoutPlanWeek week = WorkoutPlanWeek.create(
          workoutPlanId: workoutPlanId,
          planVersion: workoutPlan.version,
          startWeek: input.startWeek,
          endWeek: input.endWeek,
          phase: input.phase.value,
          scheduleMode: effectiveScheduleMode,
        );
        final int id = await _weekDao.insert(week, txn);
        _logger.info('Created workout plan week with id $id');
        return ok(
          WorkoutPlanWeekDto.fromModel(week.copyWith(id: Nullable(id))),
        );
      });
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan week for workout plan with id $workoutPlanId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create workout plan week',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanWeekDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlanWeek(int weekId, WorkoutPlanWeekInput input) async {
    _logger.info('Updating workout plan week with id $weekId');
    if (input.startWeek < 1 || input.endWeek < input.startWeek) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Invalid week range',
        ),
      );
    }
    try {
      return await _weekDao.startTransaction((txn) async {
        final WorkoutPlanWeek? week = await _weekDao.selectOne(weekId, txn);
        if (week == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan week with id $weekId not found',
            ),
          );
        }

        final WorkoutPlan? plan = await _workoutPlanDao.selectOne(
          week.workoutPlanId,
          txn,
        );
        if (plan == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan not found',
            ),
          );
        }
        final modeResult = _resolveWeekScheduleMode(
          planScheduleType: plan.scheduleType,
          requestedMode: input.scheduleMode,
          invalidInputType: SingleErrorTypes.invalidInput,
        );
        if (modeResult.isErr()) return err(modeResult.error);
        final effectiveScheduleMode = modeResult.value;

        if (effectiveScheduleMode.isMoving) {
          final blockMaxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
            scheduleMode: effectiveScheduleMode,
            startWeek: input.startWeek,
            endWeek: input.endWeek,
          );
          final existingDays = await _dayDao.selectMany(
            where: WorkoutPlanDayColumns.workoutPlanWeekId.equal,
            whereArgs: [weekId],
            trx: txn,
          );
          if (existingDays.length > blockMaxDays ||
              existingDays.any((d) => d.day > blockMaxDays)) {
            return err(
              ServiceError(
                type: SingleErrorTypes.invalidInput,
                description:
                    'A moving-days cycle can have at most $blockMaxDays days',
              ),
            );
          }
        }

        final WorkoutPlanWeek updatedWeek = week.copyWith(
          startWeek: input.startWeek,
          endWeek: input.endWeek,
          phase: input.phase,
          scheduleMode: effectiveScheduleMode,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _weekDao.update(updatedWeek, txn);
        final planTotals = await _refreshPlanScheduleTotals(
          txn,
          workoutPlanId: week.workoutPlanId,
          planVersion: week.planVersion,
        );
        // Throw inside the SQLite callback so the preceding write rolls back.
        if (planTotals.isErr()) throw planTotals.error;
        _logger.info('Updated workout plan week with id $weekId');
        return ok(WorkoutPlanWeekDto.fromModel(updatedWeek));
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Failed to update workout plan week with id $weekId', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout plan week',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutPlanWeek(
    int weekId,
  ) async {
    _logger.info('Deleting workout plan week with id $weekId');
    try {
      return await _weekDao.startTransaction((txn) async {
        final WorkoutPlanWeek? week = await _weekDao.selectOne(weekId, txn);
        if (week == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan week with id $weekId not found',
            ),
          );
        }

        final bool deleted = await _weekDao.deleteOne(weekId, txn);
        if (!deleted) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan week with id $weekId not found',
            ),
          );
        }
        final planTotals = await _refreshPlanScheduleTotals(
          txn,
          workoutPlanId: week.workoutPlanId,
          planVersion: week.planVersion,
        );
        if (planTotals.isErr()) throw planTotals.error;
        _logger.info('Deleted workout plan week with id $weekId');
        return ok(null);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Failed to delete workout plan week with id $weekId', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout plan week',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanWeekDto, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanWeek(int weekId, {int? planVersion}) async {
    _logger.info('Getting workout plan week with id $weekId');
    try {
      final WorkoutPlanWeek? week = await _weekDao.selectOne(weekId);
      if (week == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan week with id $weekId not found',
          ),
        );
      }
      if (planVersion != null && week.planVersion != planVersion) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description:
                'Workout plan week with id $weekId was not found in version $planVersion',
          ),
        );
      }

      final dayWhere = WhereBuilder()
        ..and(WorkoutPlanDayColumns.workoutPlanWeekId.equal, weekId)
        ..and(WorkoutPlanDayColumns.planVersion.equal, week.planVersion);
      final planWorkoutWhere = WhereBuilder()
        ..and(WorkoutPlanWorkoutColumns.workoutPlanWeekId.equal, weekId)
        ..and(WorkoutPlanWorkoutColumns.planVersion.equal, week.planVersion);

      final treeResults = await Future.wait([
        _dayDao.selectMany(
          where: dayWhere.where,
          whereArgs: dayWhere.args,
          orderBy: [WorkoutPlanDayColumns.day.orderAsc],
        ),
        _planWorkoutDao.selectMany(
          where: planWorkoutWhere.where,
          whereArgs: planWorkoutWhere.args,
          orderBy: [
            WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
            WorkoutPlanWorkoutColumns.position.orderAsc,
          ],
        ),
      ]);

      final List<WorkoutPlanDay> days = treeResults[0] as List<WorkoutPlanDay>;
      if (days.isEmpty) {
        _logger.info('No days found for workout plan week with id $weekId');
        return ok(WorkoutPlanWeekDto.fromModel(week));
      }

      final List<WorkoutPlanWorkout> planWorkouts =
          treeResults[1] as List<WorkoutPlanWorkout>;
      final dayDtosResult = await _buildDayDtos(
        days,
        planWorkouts,
        missingWorkoutsMessage:
            'Not all workouts found for workout plan week with id $weekId',
      );
      if (dayDtosResult.isErr()) {
        return err(dayDtosResult.error);
      }

      _logger.info('Got workout plan week with id $weekId');
      return ok(WorkoutPlanWeekDto.fromModel(week, days: dayDtosResult.value));
    } catch (e) {
      _logger.severe('Failed to get workout plan week with id $weekId', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout plan week',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanWeekDto>, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanWeeks(int workoutPlanId, {int? planVersion}) async {
    _logger.info(
      'Getting workout plan weeks for workout plan with id $workoutPlanId',
    );
    try {
      final WorkoutPlan? plan = await _workoutPlanDao.selectOne(workoutPlanId);
      if (plan == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan with id $workoutPlanId not found',
          ),
        );
      }
      final int resolvedPlanVersion = planVersion ?? plan.version;

      final weekWhere = WhereBuilder()
        ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, workoutPlanId)
        ..and(WorkoutPlanWeekColumns.planVersion.equal, resolvedPlanVersion);
      final dayWhere = WhereBuilder()
        ..and(WorkoutPlanDayColumns.workoutPlanId.equal, workoutPlanId)
        ..and(WorkoutPlanDayColumns.planVersion.equal, resolvedPlanVersion);
      final planWorkoutWhere = WhereBuilder()
        ..and(WorkoutPlanWorkoutColumns.workoutPlanId.equal, workoutPlanId)
        ..and(WorkoutPlanWorkoutColumns.planVersion.equal, resolvedPlanVersion);

      final treeResults = await Future.wait([
        _weekDao.selectMany(
          where: weekWhere.where,
          whereArgs: weekWhere.args,
          orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
        ),
        _dayDao.selectMany(
          where: dayWhere.where,
          whereArgs: dayWhere.args,
          orderBy: [
            WorkoutPlanDayColumns.workoutPlanWeekId.orderAsc,
            WorkoutPlanDayColumns.day.orderAsc,
          ],
        ),
        _planWorkoutDao.selectMany(
          where: planWorkoutWhere.where,
          whereArgs: planWorkoutWhere.args,
          orderBy: [
            WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
            WorkoutPlanWorkoutColumns.position.orderAsc,
          ],
        ),
      ]);

      final List<WorkoutPlanWeek> weeks =
          treeResults[0] as List<WorkoutPlanWeek>;
      if (weeks.isEmpty) {
        _logger.info('No weeks found for workout plan with id $workoutPlanId');
        return ok([]);
      }

      final List<WorkoutPlanDay> days = treeResults[1] as List<WorkoutPlanDay>;
      if (days.isEmpty) {
        _logger.info('No days found for workout plan with id $workoutPlanId');
        return ok(
          weeks.map((week) => WorkoutPlanWeekDto.fromModel(week)).toList(),
        );
      }

      final List<WorkoutPlanWorkout> planWorkouts =
          treeResults[2] as List<WorkoutPlanWorkout>;
      final dayDtosResult = await _buildDayDtos(
        days,
        planWorkouts,
        missingWorkoutsMessage:
            'Not all workouts found for workout plan with id $workoutPlanId',
      );
      if (dayDtosResult.isErr()) {
        return err(dayDtosResult.error);
      }

      final daysMap = <int, List<WorkoutPlanDayDto>>{};
      final dayDtos = dayDtosResult.value;
      for (int i = 0; i < days.length; i++) {
        daysMap
            .putIfAbsent(days[i].workoutPlanWeekId, () => [])
            .add(dayDtos[i]);
      }

      _logger.info(
        'Got workout plan weeks for workout plan with id $workoutPlanId',
      );
      return ok(
        weeks
            .map(
              (week) =>
                  WorkoutPlanWeekDto.fromModel(week, days: daysMap[week.id]),
            )
            .toList(),
      );
    } catch (e) {
      _logger.severe(
        'Failed to get workout plan weeks for workout plan with id $workoutPlanId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout plan weeks',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDayDto, ServiceError<SingleErrorTypes>>>
  createWorkoutPlanDay({
    required int workoutPlanWeekId,
    required List<WeekWorkoutInput> workouts,
    int? day,
    bool isOptional = false,
  }) async {
    _logger.info(
      'Creating workout plan day for workout week with id $workoutPlanWeekId',
    );

    if (workouts.isEmpty) {
      _logger.warning('Workouts cannot be empty');
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Workouts cannot be empty',
        ),
      );
    }

    try {
      return await _dayDao.startTransaction((txn) async {
        final WorkoutPlanWeek? week = await _weekDao.selectOne(
          workoutPlanWeekId,
          txn,
        );
        if (week == null) {
          _logger.warning(
            'Workout plan week with id $workoutPlanWeekId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan week with id $workoutPlanWeekId not found',
            ),
          );
        }

        final maxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
          scheduleMode: week.scheduleMode,
          startWeek: week.startWeek,
          endWeek: week.endWeek,
        );
        if (day != null && (day < 1 || day > maxDays)) {
          return err(
            ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Day must be between 1 and $maxDays',
            ),
          );
        }

        final uniqueWorkoutIds = workouts.map((e) => e.workoutId).toSet();
        final workoutModelsResult = await selectManyInChunks(
          failureType: SingleErrorTypes.operationFailure,
          dao: _workoutDao,
          column: WorkoutColumns.id,
          values: uniqueWorkoutIds,
          trx: txn,
        );
        if (workoutModelsResult.isErr()) return err(workoutModelsResult.error);
        final workoutModels = workoutModelsResult.value;
        if (workoutModels.length != uniqueWorkoutIds.length) {
          _logger.warning('Not all workouts found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Not all workouts found',
            ),
          );
        }
        final workoutMap = workoutModels.fold<Map<int, WorkoutDto>>({}, (
          map,
          workout,
        ) {
          map[workout.id!] = WorkoutDto.fromModel(workout);
          return map;
        });

        final siblings = await _dayDao.selectMany(
          where: WorkoutPlanDayColumns.workoutPlanWeekId.equal,
          whereArgs: [workoutPlanWeekId],
          trx: txn,
        );
        final occupiedDays = siblings.map((sibling) => sibling.day).toSet();
        final firstFreeDay = Iterable<int>.generate(
          maxDays,
          (index) => index + 1,
        ).where((day) => !occupiedDays.contains(day)).firstOrNull;
        if (firstFreeDay == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Workout plan week already has $maxDays days',
            ),
          );
        }
        final dayInt = day ?? firstFreeDay;
        int shiftUntil = dayInt;
        while (occupiedDays.contains(shiftUntil)) {
          shiftUntil++;
        }
        if (shiftUntil > maxDays) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'No available day at or after the requested day',
            ),
          );
        }
        final planDay = WorkoutPlanDay.create(
          workoutPlanId: week.workoutPlanId,
          workoutPlanWeekId: workoutPlanWeekId,
          planVersion: week.planVersion,
          day: dayInt,
          totalWorkouts: workouts.length,
          isOptional: isOptional,
        );
        if (shiftUntil > dayInt) {
          final now = DateUtilities.getNowUtcUnix();
          await txn.rawUpdate(
            '''
            UPDATE ${WorkoutPlanDay.table}
            SET ${WorkoutPlanDayColumns.day.value} = ${WorkoutPlanDayColumns.day.value} + 1,
                ${WorkoutPlanDayColumns.updatedAt.value} = ?
            WHERE ${WorkoutPlanDayColumns.workoutPlanWeekId.equal}
              AND ${WorkoutPlanDayColumns.day.greaterThanOrEqual}
              AND ${WorkoutPlanDayColumns.day.lessThan}
            ''',
            [now, workoutPlanWeekId, dayInt, shiftUntil],
          );
        }

        final int planDayId = await _dayDao.insert(planDay, txn);
        final List<WorkoutPlanWorkout> planWorkouts = [];

        for (int i = 0; i < workouts.length; i++) {
          final workout = workouts[i];
          final WorkoutPlanWorkout planWorkout = WorkoutPlanWorkout.create(
            position: i + 1,
            workoutPlanId: week.workoutPlanId,
            workoutPlanWeekId: workoutPlanWeekId,
            workoutPlanDayId: planDayId,
            planVersion: week.planVersion,
            workoutId: workout.workoutId,
            isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
              isDayOptional: isOptional,
              isWorkoutOptional: workout.isOptional,
            ),
            timeOfDay: workout.timeOfDay,
          );
          final int planWorkoutId = await _planWorkoutDao.insert(
            planWorkout,
            txn,
          );
          planWorkouts.add(planWorkout.copyWith(id: Nullable(planWorkoutId)));
        }

        final totalsResult = await _refreshWeekAndPlanScheduleTotals(
          txn,
          workoutPlanWeekId: workoutPlanWeekId,
          workoutPlanId: week.workoutPlanId,
          planVersion: week.planVersion,
        );
        if (totalsResult.isErr()) throw totalsResult.error;

        _logger.info('Created workout plan day with id $planDayId');
        return ok(
          WorkoutPlanDayDto.fromModel(
            planDay.copyWith(id: Nullable(planDayId)),
            planWorkouts: planWorkouts
                .map(
                  (e) => WorkoutPlanWorkoutDto.fromModel(
                    e,
                    workout: workoutMap[e.workoutId],
                  ),
                )
                .toList(),
          ),
        );
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan day for workout week with id $workoutPlanWeekId and day $day',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to create workout plan day with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDayDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlanDay({
    required int workoutPlanDayId,
    required int day,
    bool? isOptional,
  }) async {
    _logger.info(
      'Updating workout plan day with id $workoutPlanDayId and day $day',
    );

    try {
      return await _dayDao.startTransaction((txn) async {
        final WorkoutPlanDay? planDay = await _dayDao.selectOne(
          workoutPlanDayId,
          txn,
        );
        if (planDay == null) {
          _logger.warning(
            'Workout plan day with id $workoutPlanDayId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan day with id $workoutPlanDayId not found',
            ),
          );
        }

        final week = await _weekDao.selectOne(planDay.workoutPlanWeekId, txn);
        if (week == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan week with id ${planDay.workoutPlanWeekId} not found',
            ),
          );
        }
        final maxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
          scheduleMode: week.scheduleMode,
          startWeek: week.startWeek,
          endWeek: week.endWeek,
        );
        if (day < 1 || day > maxDays) {
          return err(
            ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Day must be between 1 and $maxDays',
            ),
          );
        }

        final nextOptional = isOptional ?? planDay.isOptional;
        if (planDay.isRestDay && nextOptional) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Rest days cannot be optional',
            ),
          );
        }

        final int oldDay = planDay.day;
        final bool optionalChanged = nextOptional != planDay.isOptional;
        final planWorkouts = await _planWorkoutDao.selectMany(
          where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
          whereArgs: [workoutPlanDayId],
          orderBy: [WorkoutPlanWorkoutColumns.position.orderAsc],
          trx: txn,
        );

        final now = DateUtilities.getNowUtcUnix();
        final resolvedPlanDay = (day == oldDay && !optionalChanged)
            ? planDay
            : planDay.copyWith(
                day: day,
                isOptional: nextOptional,
                updatedAt: now,
              );
        final updatedPlanWorkouts = optionalChanged
            ? planWorkouts
                  .map(
                    (pw) =>
                        pw.copyWith(isOptional: nextOptional, updatedAt: now),
                  )
                  .toList()
            : planWorkouts;
        final dayDtosResult = await _buildDayDtos(
          [resolvedPlanDay],
          updatedPlanWorkouts,
          txn: txn,
          missingWorkoutsMessage:
              'Workout plan day with id $workoutPlanDayId not found',
        );
        if (dayDtosResult.isErr()) {
          return err(dayDtosResult.error);
        }

        if (day != oldDay) {
          if (day < oldDay) {
            await txn.rawUpdate(
              '''
              UPDATE ${WorkoutPlanDay.table}
              SET ${WorkoutPlanDayColumns.day.value} = ${WorkoutPlanDayColumns.day.value} + 1,
                  ${WorkoutPlanDayColumns.updatedAt.value} = ?
              WHERE ${WorkoutPlanDayColumns.workoutPlanWeekId.equal}
                AND ${WorkoutPlanDayColumns.day.greaterThanOrEqual}
                AND ${WorkoutPlanDayColumns.day.lessThan}
                AND ${WorkoutPlanDayColumns.id.notEqual}
              ''',
              [now, planDay.workoutPlanWeekId, day, oldDay, workoutPlanDayId],
            );
          } else {
            await txn.rawUpdate(
              '''
              UPDATE ${WorkoutPlanDay.table}
              SET ${WorkoutPlanDayColumns.day.value} = ${WorkoutPlanDayColumns.day.value} - 1,
                  ${WorkoutPlanDayColumns.updatedAt.value} = ?
              WHERE ${WorkoutPlanDayColumns.workoutPlanWeekId.equal}
                AND ${WorkoutPlanDayColumns.day.greaterThan}
                AND ${WorkoutPlanDayColumns.day.lessThanOrEqual}
                AND ${WorkoutPlanDayColumns.id.notEqual}
              ''',
              [now, planDay.workoutPlanWeekId, oldDay, day, workoutPlanDayId],
            );
          }
        }
        if (day != oldDay || optionalChanged) {
          await _dayDao.update(resolvedPlanDay, txn);
        }
        if (optionalChanged) {
          await txn.rawUpdate(
            '''
            UPDATE ${WorkoutPlanWorkout.table}
            SET ${WorkoutPlanWorkoutColumns.isOptional.value} = ?,
                ${WorkoutPlanWorkoutColumns.updatedAt.value} = ?
            WHERE ${WorkoutPlanWorkoutColumns.workoutPlanDayId.equal}
            ''',
            [nextOptional ? 1 : 0, now, workoutPlanDayId],
          );
          final totalsResult = await _refreshWeekAndPlanScheduleTotals(
            txn,
            workoutPlanWeekId: planDay.workoutPlanWeekId,
            workoutPlanId: planDay.workoutPlanId,
            planVersion: planDay.planVersion,
          );
          if (totalsResult.isErr()) throw totalsResult.error;
        } else if (day != oldDay && week.scheduleMode.isMoving) {
          final planTotals = await _refreshPlanScheduleTotals(
            txn,
            workoutPlanId: planDay.workoutPlanId,
            planVersion: planDay.planVersion,
          );
          if (planTotals.isErr()) throw planTotals.error;
        }

        _logger.info('Updated workout plan day with id $workoutPlanDayId');
        return ok(dayDtosResult.value.first);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to update workout plan day with id $workoutPlanDayId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to update workout plan day with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutPlanDay(
    int workoutPlanDayId,
  ) async {
    _logger.info('Deleting workout plan day with id $workoutPlanDayId');
    try {
      return await _dayDao.startTransaction((txn) async {
        final WorkoutPlanDay? planDay = await _dayDao.selectOne(
          workoutPlanDayId,
          txn,
        );
        if (planDay == null) {
          _logger.warning(
            'Workout plan day with id $workoutPlanDayId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan day with id $workoutPlanDayId not found',
            ),
          );
        }

        final WorkoutPlanWeek? parentWeek = await _weekDao.selectOne(
          planDay.workoutPlanWeekId,
          txn,
        );
        final isMovingWeek = parentWeek?.scheduleMode.isMoving ?? false;
        final int day = planDay.day;
        final int daysCount = await _dayDao.count(
          where: WorkoutPlanDayColumns.workoutPlanWeekId.equal,
          whereArgs: [planDay.workoutPlanWeekId],
          trx: txn,
        );
        if (isMovingWeek && daysCount <= 1) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'A moving-days cycle must have at least 1 day',
            ),
          );
        }
        final deleted = await _dayDao.deleteOne(workoutPlanDayId, txn);
        if (!deleted) {
          return err(
            ServiceError(
              type: SingleErrorTypes.operationFailure,
              description:
                  'Failed to delete workout plan day with id $workoutPlanDayId',
            ),
          );
        }

        if (day < daysCount) {
          final now = DateUtilities.getNowUtcUnix();
          await txn.rawUpdate(
            '''
            UPDATE ${WorkoutPlanDay.table}
            SET ${WorkoutPlanDayColumns.day.value} = ${WorkoutPlanDayColumns.day.value} - 1,
                ${WorkoutPlanDayColumns.updatedAt.value} = ?
            WHERE ${WorkoutPlanDayColumns.workoutPlanWeekId.equal}
              AND ${WorkoutPlanDayColumns.day.greaterThan}
            ''',
            [now, planDay.workoutPlanWeekId, day],
          );
        }

        if (!planDay.isRestDay) {
          final weekTotals = await _refreshWeekScheduleTotals(
            txn,
            workoutPlanWeekId: planDay.workoutPlanWeekId,
          );
          if (weekTotals.isErr()) throw weekTotals.error;
        }
        if (!planDay.isRestDay || isMovingWeek) {
          final planTotals = await _refreshPlanScheduleTotals(
            txn,
            workoutPlanId: planDay.workoutPlanId,
            planVersion: planDay.planVersion,
          );
          if (planTotals.isErr()) throw planTotals.error;
        }

        _logger.info('Deleted workout plan day with id $workoutPlanDayId');
        return ok(null);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to delete workout plan day with id $workoutPlanDayId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to delete workout plan day with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDayDto, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanDay(int workoutPlanDayId) async {
    _logger.info('Getting workout plan day with id $workoutPlanDayId');
    try {
      final WorkoutPlanDay? planDay = await _dayDao.selectOne(workoutPlanDayId);
      if (planDay == null) {
        _logger.warning('Workout plan day with id $workoutPlanDayId not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan day with id $workoutPlanDayId not found',
          ),
        );
      }

      final List<WorkoutPlanWorkout> planWorkouts = await _planWorkoutDao
          .selectMany(
            where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
            whereArgs: [workoutPlanDayId],
            orderBy: [WorkoutPlanWorkoutColumns.position.orderAsc],
          );
      final dayDtosResult = await _buildDayDtos(
        [planDay],
        planWorkouts,
        missingWorkoutsMessage:
            'Workout plan day with id $workoutPlanDayId not found',
      );
      if (dayDtosResult.isErr()) {
        return err(dayDtosResult.error);
      }

      _logger.info('Got workout plan day with id $workoutPlanDayId');
      return ok(dayDtosResult.value.first);
    } catch (e) {
      _logger.severe(
        'Failed to get workout plan day with id $workoutPlanDayId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get workout plan day with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanDayDto>, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanDays(int workoutPlanWeekId, {int? planVersion}) async {
    _logger.info(
      'Getting workout plan days with workout plan week id $workoutPlanWeekId',
    );
    try {
      final WorkoutPlanWeek? planWeek = await _weekDao.selectOne(
        workoutPlanWeekId,
      );
      if (planWeek == null) {
        _logger.warning(
          'Workout plan week with id $workoutPlanWeekId not found',
        );
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description:
                'Workout plan week with id $workoutPlanWeekId not found',
          ),
        );
      }
      final int resolvedPlanVersion = planVersion ?? planWeek.planVersion;
      final dayWhere = WhereBuilder()
        ..and(WorkoutPlanDayColumns.workoutPlanWeekId.equal, workoutPlanWeekId)
        ..and(WorkoutPlanDayColumns.planVersion.equal, resolvedPlanVersion);
      final planWorkoutWhere = WhereBuilder()
        ..and(
          WorkoutPlanWorkoutColumns.workoutPlanWeekId.equal,
          workoutPlanWeekId,
        )
        ..and(WorkoutPlanWorkoutColumns.planVersion.equal, resolvedPlanVersion);

      final treeResults = await Future.wait([
        _dayDao.selectMany(
          where: dayWhere.where,
          whereArgs: dayWhere.args,
          orderBy: [WorkoutPlanDayColumns.day.orderAsc],
        ),
        _planWorkoutDao.selectMany(
          where: planWorkoutWhere.where,
          whereArgs: planWorkoutWhere.args,
          orderBy: [
            WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
            WorkoutPlanWorkoutColumns.position.orderAsc,
          ],
        ),
      ]);

      final List<WorkoutPlanDay> planDays =
          treeResults[0] as List<WorkoutPlanDay>;
      if (planDays.isEmpty) {
        return ok([]);
      }

      final List<WorkoutPlanWorkout> planWorkouts =
          treeResults[1] as List<WorkoutPlanWorkout>;
      final dayDtosResult = await _buildDayDtos(
        planDays,
        planWorkouts,
        missingWorkoutsMessage:
            'Workout plan week with id $workoutPlanWeekId not found',
      );
      if (dayDtosResult.isErr()) {
        return err(dayDtosResult.error);
      }

      _logger.info(
        'Got workout plan days with workout plan week id $workoutPlanWeekId',
      );
      return ok(dayDtosResult.value);
    } catch (e) {
      _logger.severe(
        'Failed to get workout plan days with workout plan week id $workoutPlanWeekId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get workout plan days with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanWorkoutDto, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanWorkout(int workoutPlanWorkoutId) async {
    _logger.info('Getting workout plan workout with id $workoutPlanWorkoutId');
    try {
      final WorkoutPlanWorkout? planWorkout = await _planWorkoutDao.selectOne(
        workoutPlanWorkoutId,
      );
      if (planWorkout == null) {
        _logger.warning(
          'Workout plan workout with id $workoutPlanWorkoutId not found',
        );
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description:
                'Workout plan workout with id $workoutPlanWorkoutId not found',
          ),
        );
      }

      final Workout? workout = await _workoutDao.selectOne(
        planWorkout.workoutId,
      );
      if (workout == null) {
        _logger.warning('Workout with id ${planWorkout.workoutId} not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout with id ${planWorkout.workoutId} not found',
          ),
        );
      }

      _logger.info('Got workout plan workout with id $workoutPlanWorkoutId');
      return ok(
        WorkoutPlanWorkoutDto.fromModel(
          planWorkout,
          workout: WorkoutDto.fromModel(workout),
        ),
      );
    } catch (e) {
      _logger.severe(
        'Failed to get workout plan workout with id $workoutPlanWorkoutId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get workout plan workout with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanWorkoutDto, ServiceError<SingleErrorTypes>>>
  createWorkoutPlanWorkout(
    int workoutPlanDayId,
    WorkoutPlanWorkoutInput input,
  ) async {
    _logger.info(
      "Creating workout plan workout for workout plan day with id $workoutPlanDayId",
    );
    try {
      final Workout? workout = await _workoutDao.selectOne(input.workoutId);
      if (workout == null) {
        _logger.warning('Workout with id ${input.workoutId} not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout with id ${input.workoutId} not found',
          ),
        );
      }
      return await _planWorkoutDao.startTransaction((txn) async {
        final WorkoutPlanDay? planDay = await _dayDao.selectOne(
          workoutPlanDayId,
          txn,
        );
        if (planDay == null) {
          _logger.warning(
            'Workout plan day with id $workoutPlanDayId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan day with id $workoutPlanDayId not found',
            ),
          );
        }

        final int count = await _planWorkoutDao.count(
          where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
          whereArgs: [workoutPlanDayId],
          trx: txn,
        );
        final int finalPosition = count + 1;
        final int intPosition = input.position ?? finalPosition;
        final int workoutPosition = intPosition > finalPosition
            ? finalPosition
            : intPosition;
        final WorkoutPlanWorkout planWorkout = WorkoutPlanWorkout.create(
          workoutPlanId: planDay.workoutPlanId,
          workoutPlanWeekId: planDay.workoutPlanWeekId,
          workoutPlanDayId: workoutPlanDayId,
          planVersion: planDay.planVersion,
          workoutId: input.workoutId,
          position: workoutPosition,
          isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
            isDayOptional: planDay.isOptional,
            isWorkoutOptional: input.isOptional,
          ),
          timeOfDay: input.timeOfDay.value,
        );

        if (workoutPosition != finalPosition) {
          final now = DateUtilities.getNowUtcUnix();
          await txn.rawUpdate(
            '''
            UPDATE ${WorkoutPlanWorkout.table}
            SET ${WorkoutPlanWorkoutColumns.position.value} = ${WorkoutPlanWorkoutColumns.position.value} + 1,
                ${WorkoutPlanWorkoutColumns.updatedAt.value} = ?
            WHERE ${WorkoutPlanWorkoutColumns.workoutPlanDayId.equal}
              AND ${WorkoutPlanWorkoutColumns.position.greaterThanOrEqual}
            ''',
            [now, workoutPlanDayId, workoutPosition],
          );
        }

        final int id = await _planWorkoutDao.insert(planWorkout, txn);
        final dayTotals = await _refreshDayWorkoutsTotal(
          txn,
          workoutPlanDayId: workoutPlanDayId,
        );
        if (dayTotals.isErr()) throw dayTotals.error;
        if (!planDay.isRestDay) {
          final totalsResult = await _refreshWeekAndPlanScheduleTotals(
            txn,
            workoutPlanWeekId: planDay.workoutPlanWeekId,
            workoutPlanId: planDay.workoutPlanId,
            planVersion: planDay.planVersion,
          );
          if (totalsResult.isErr()) throw totalsResult.error;
        }

        _logger.info(
          'Created workout plan workout for workout plan day with id $workoutPlanDayId',
        );
        return ok(
          WorkoutPlanWorkoutDto.fromModel(
            planWorkout.copyWith(id: Nullable(id)),
            workout: WorkoutDto.fromModel(workout),
          ),
        );
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan workout for workout plan day with id $workoutPlanDayId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to create workout plan workout with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanWorkoutDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlanWorkout(
    int workoutPlanWorkoutId,
    WorkoutPlanWorkoutInput input,
  ) async {
    _logger.info('Updating workout plan workout with id $workoutPlanWorkoutId');
    try {
      return await _planWorkoutDao.startTransaction((txn) async {
        final WorkoutPlanWorkout? planWorkout = await _planWorkoutDao.selectOne(
          workoutPlanWorkoutId,
          txn,
        );
        if (planWorkout == null) {
          _logger.warning(
            'Workout plan workout with id $workoutPlanWorkoutId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan workout with id $workoutPlanWorkoutId not found',
            ),
          );
        }

        final Workout? workout = await _workoutDao.selectOne(
          input.workoutId,
          txn,
        );
        if (workout == null) {
          _logger.warning('Workout with id ${input.workoutId} not found');
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout with id ${input.workoutId} not found',
            ),
          );
        }

        final WorkoutPlanDay? planDay = await _dayDao.selectOne(
          planWorkout.workoutPlanDayId,
          txn,
        );
        if (planDay == null) {
          _logger.warning(
            'Workout plan day with id ${planWorkout.workoutPlanDayId} not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan day with id ${planWorkout.workoutPlanDayId} not found',
            ),
          );
        }

        final bool effectiveOptional =
            WorkoutPlanScheduleUtils.effectiveOptional(
              isDayOptional: planDay.isOptional,
              isWorkoutOptional: input.isOptional,
            );
        final bool optionalChanged =
            effectiveOptional != planWorkout.isOptional;
        final int oldPosition = planWorkout.position;
        final int requestedPosition = input.position ?? oldPosition;
        final int workoutPosition;
        if (requestedPosition == oldPosition) {
          workoutPosition = oldPosition;
        } else {
          final int finalPosition = await _planWorkoutDao.count(
            where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
            whereArgs: [planWorkout.workoutPlanDayId],
            trx: txn,
          );
          workoutPosition = requestedPosition > finalPosition
              ? finalPosition
              : requestedPosition;
        }

        final now = DateUtilities.getNowUtcUnix();
        final WorkoutPlanWorkout updatedPlanWorkout = planWorkout.copyWith(
          workoutId: input.workoutId,
          position: workoutPosition,
          timeOfDay: input.timeOfDay,
          isOptional: effectiveOptional,
          updatedAt: now,
        );

        await _planWorkoutDao.update(updatedPlanWorkout, txn);
        if (workoutPosition != oldPosition) {
          if (workoutPosition > oldPosition) {
            await txn.rawUpdate(
              '''
              UPDATE ${WorkoutPlanWorkout.table}
              SET ${WorkoutPlanWorkoutColumns.position.value} = ${WorkoutPlanWorkoutColumns.position.value} - 1,
                  ${WorkoutPlanWorkoutColumns.updatedAt.value} = ?
              WHERE ${WorkoutPlanWorkoutColumns.workoutPlanDayId.equal}
                AND ${WorkoutPlanWorkoutColumns.position.greaterThan}
                AND ${WorkoutPlanWorkoutColumns.position.lessThanOrEqual}
                AND ${WorkoutPlanWorkoutColumns.id.notEqual}
              ''',
              [
                now,
                planWorkout.workoutPlanDayId,
                oldPosition,
                workoutPosition,
                workoutPlanWorkoutId,
              ],
            );
          } else {
            await txn.rawUpdate(
              '''
              UPDATE ${WorkoutPlanWorkout.table}
              SET ${WorkoutPlanWorkoutColumns.position.value} = ${WorkoutPlanWorkoutColumns.position.value} + 1,
                  ${WorkoutPlanWorkoutColumns.updatedAt.value} = ?
              WHERE ${WorkoutPlanWorkoutColumns.workoutPlanDayId.equal}
                AND ${WorkoutPlanWorkoutColumns.position.greaterThanOrEqual}
                AND ${WorkoutPlanWorkoutColumns.position.lessThan}
                AND ${WorkoutPlanWorkoutColumns.id.notEqual}
              ''',
              [
                now,
                planWorkout.workoutPlanDayId,
                workoutPosition,
                oldPosition,
                workoutPlanWorkoutId,
              ],
            );
          }
        }
        if (optionalChanged) {
          final totalsResult = await _refreshWeekAndPlanScheduleTotals(
            txn,
            workoutPlanWeekId: planWorkout.workoutPlanWeekId,
            workoutPlanId: planWorkout.workoutPlanId,
            planVersion: planWorkout.planVersion,
          );
          if (totalsResult.isErr()) throw totalsResult.error;
        }

        _logger.info(
          'Updated workout plan workout with id $workoutPlanWorkoutId',
        );
        return ok(
          WorkoutPlanWorkoutDto.fromModel(
            updatedPlanWorkout,
            workout: WorkoutDto.fromModel(workout),
          ),
        );
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to update workout plan workout with id $workoutPlanWorkoutId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to update workout plan workout with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  deleteWorkoutPlanWorkout({required int workoutPlanWorkoutId}) async {
    _logger.info('Deleting workout plan workout with id $workoutPlanWorkoutId');
    try {
      return await _planWorkoutDao.startTransaction((txn) async {
        final WorkoutPlanWorkout? planWorkout = await _planWorkoutDao.selectOne(
          workoutPlanWorkoutId,
          txn,
        );
        if (planWorkout == null) {
          _logger.warning(
            'Workout plan workout with id $workoutPlanWorkoutId not found',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description:
                  'Workout plan workout with id $workoutPlanWorkoutId not found',
            ),
          );
        }

        final int finalPosition = await _planWorkoutDao.count(
          where: WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
          whereArgs: [planWorkout.workoutPlanDayId],
          trx: txn,
        );
        if (finalPosition == 1) {
          _logger.warning(
            'Workout plan workout with id $workoutPlanWorkoutId is the last workout in the workout plan day',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.operationFailure,
              description:
                  'Workout plan workout with id $workoutPlanWorkoutId is the last workout in the workout plan day',
            ),
          );
        }

        final deleted = await _planWorkoutDao.deleteOne(
          workoutPlanWorkoutId,
          txn,
        );
        if (!deleted) {
          _logger.warning(
            'Failed to delete plan workout with id: $workoutPlanWorkoutId',
          );
          return err(
            ServiceError(
              type: SingleErrorTypes.operationFailure,
              description:
                  'Failed to delete workout plan workout with id: $workoutPlanWorkoutId',
            ),
          );
        }

        if (planWorkout.position != finalPosition) {
          final now = DateUtilities.getNowUtcUnix();
          await txn.rawUpdate(
            '''
            UPDATE ${WorkoutPlanWorkout.table}
            SET ${WorkoutPlanWorkoutColumns.position.value} = ${WorkoutPlanWorkoutColumns.position.value} - 1,
                ${WorkoutPlanWorkoutColumns.updatedAt.value} = ?
            WHERE ${WorkoutPlanWorkoutColumns.workoutPlanDayId.equal}
              AND ${WorkoutPlanWorkoutColumns.position.greaterThan}
            ''',
            [now, planWorkout.workoutPlanDayId, planWorkout.position],
          );
        }

        final dayTotals = await _refreshDayWorkoutsTotal(
          txn,
          workoutPlanDayId: planWorkout.workoutPlanDayId,
        );
        if (dayTotals.isErr()) throw dayTotals.error;
        final WorkoutPlanDay? planDay = await _dayDao.selectOne(
          planWorkout.workoutPlanDayId,
          txn,
        );
        if (planDay == null || !planDay.isRestDay) {
          final totalsResult = await _refreshWeekAndPlanScheduleTotals(
            txn,
            workoutPlanWeekId: planWorkout.workoutPlanWeekId,
            workoutPlanId: planWorkout.workoutPlanId,
            planVersion: planWorkout.planVersion,
          );
          if (totalsResult.isErr()) throw totalsResult.error;
        }

        _logger.info(
          'Deleted workout plan workout with id $workoutPlanWorkoutId',
        );
        return ok(null);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe(
        'Failed to delete workout plan workout with id $workoutPlanWorkoutId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to delete workout plan workout with err: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanDayDto>, ServiceError<SingleErrorTypes>>>
  _buildDayDtos(
    List<WorkoutPlanDay> days,
    List<WorkoutPlanWorkout> planWorkouts, {
    required String missingWorkoutsMessage,
    Transaction? txn,
  }) async {
    if (planWorkouts.isEmpty) {
      return ok(days.map((d) => WorkoutPlanDayDto.fromModel(d)).toList());
    }

    final workoutIds = planWorkouts.map((pw) => pw.workoutId).toSet();
    final workoutsResult = await selectManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _workoutDao,
      column: WorkoutColumns.id,
      values: workoutIds,
      trx: txn,
    );
    if (workoutsResult.isErr()) return err(workoutsResult.error);
    final workouts = workoutsResult.value;
    if (workouts.length != workoutIds.length) {
      _logger.warning(missingWorkoutsMessage);
      return err(
        ServiceError(
          type: SingleErrorTypes.notFound,
          description: missingWorkoutsMessage,
        ),
      );
    }

    final workoutMap = <int, WorkoutDto>{
      for (final workout in workouts)
        workout.id!: WorkoutDto.fromModel(workout),
    };
    final planWorkoutsMap = <int, List<WorkoutPlanWorkoutDto>>{};
    for (final pw in planWorkouts) {
      planWorkoutsMap
          .putIfAbsent(pw.workoutPlanDayId, () => [])
          .add(
            WorkoutPlanWorkoutDto.fromModel(
              pw,
              workout: workoutMap[pw.workoutId],
            ),
          );
    }

    return ok(
      days
          .map(
            (day) => WorkoutPlanDayDto.fromModel(
              day,
              planWorkouts: planWorkoutsMap[day.id],
            ),
          )
          .toList(),
    );
  }

  Result<WorkoutPlanWeekScheduleMode, ServiceError<E>>
  _resolveWeekScheduleMode<E extends ErrorTypes>({
    required WorkoutPlanScheduleType planScheduleType,
    required WorkoutPlanWeekScheduleMode requestedMode,
    required E invalidInputType,
  }) {
    if (planScheduleType.isMoving) {
      return ok(WorkoutPlanWeekScheduleMode.moving);
    }
    if (requestedMode.isMoving) {
      return err(
        ServiceError(
          type: invalidInputType,
          description:
              'Moving schedule mode requires a moving-days workout plan',
        ),
      );
    }
    return ok(requestedMode);
  }

  Result<({WorkoutPlanWeekScheduleMode mode, int maxDays}), ServiceError<E>>
  _validateWeekBlock<E extends ErrorTypes>({
    required WorkoutPlanScheduleType planScheduleType,
    required WorkoutPlanWeekScheduleMode requestedMode,
    required int startWeek,
    required int endWeek,
    required Iterable<({bool isRestDay, bool isOptional})> days,
    required E invalidInputType,
  }) {
    final modeResult = _resolveWeekScheduleMode(
      planScheduleType: planScheduleType,
      requestedMode: requestedMode,
      invalidInputType: invalidInputType,
    );
    if (modeResult.isErr()) return err(modeResult.error);
    final effectiveMode = modeResult.value;
    final maxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
      scheduleMode: effectiveMode,
      startWeek: startWeek,
      endWeek: endWeek,
    );

    if (effectiveMode.isMoving && days.isEmpty) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'A moving-days cycle must have at least 1 day',
        ),
      );
    }
    if (days.length > maxDays) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: effectiveMode.isMoving
              ? 'A moving-days cycle can have at most $maxDays days'
              : 'A week can have at most $maxDays days',
        ),
      );
    }
    for (final day in days) {
      if (day.isRestDay && day.isOptional) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Rest days cannot be optional',
          ),
        );
      }
    }
    return ok((mode: effectiveMode, maxDays: maxDays));
  }

  Result<List<WorkoutPlanWeekScheduleMode>, ServiceError<SingleErrorTypes>>
  _validateVersionWeeks(
    List<WorkoutPlanWeekBatchCreateInput> sortedWeeks,
    WorkoutPlanScheduleType scheduleType,
  ) {
    final resolvedModes = <WorkoutPlanWeekScheduleMode>[];
    for (int i = 0; i < sortedWeeks.length; i++) {
      final week = sortedWeeks[i];
      if (week.startWeek < 1 ||
          week.endWeek < week.startWeek ||
          week.endWeek > week.startWeek + 11) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Invalid week range. Each block must span 1 to 12 weeks',
          ),
        );
      }
      if (i > 0) {
        final previous = sortedWeeks[i - 1];
        if (week.startWeek != previous.endWeek + 1) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Week blocks must be contiguous and cannot overlap or leave gaps',
            ),
          );
        }
      }

      final blockValidation = _validateWeekBlock(
        planScheduleType: scheduleType,
        requestedMode: week.scheduleMode,
        startWeek: week.startWeek,
        endWeek: week.endWeek,
        days: week.days.map(
          (d) => (isRestDay: d.isRestDay, isOptional: d.isOptional),
        ),
        invalidInputType: SingleErrorTypes.invalidInput,
      );
      if (blockValidation.isErr()) return err(blockValidation.error);
      final (:mode, maxDays: blockMaxDays) = blockValidation.value;
      resolvedModes.add(mode);

      final seenDays = <int>{};
      for (final day in week.days) {
        if (day.day < 1 || day.day > blockMaxDays) {
          return err(
            ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Day must be between 1 and $blockMaxDays',
            ),
          );
        }
        if (!seenDays.add(day.day)) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Day numbers must be unique within a week',
            ),
          );
        }
        if (day.isRestDay && day.workouts.isNotEmpty) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Rest days cannot have workouts',
            ),
          );
        }
        if (!day.isRestDay &&
            (day.workouts.isEmpty || day.workouts.length > 3)) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Workout days must include between 1 and 3 workouts',
            ),
          );
        }
      }
    }
    return ok(resolvedModes);
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _refreshWeekAndPlanScheduleTotals(
    Transaction txn, {
    required int workoutPlanWeekId,
    required int workoutPlanId,
    required int planVersion,
  }) async {
    final weekTotals = await _refreshWeekScheduleTotals(
      txn,
      workoutPlanWeekId: workoutPlanWeekId,
    );
    if (weekTotals.isErr()) return err(weekTotals.error);
    return _refreshPlanScheduleTotals(
      txn,
      workoutPlanId: workoutPlanId,
      planVersion: planVersion,
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _refreshPlanScheduleTotals(
    Transaction txn, {
    required int workoutPlanId,
    required int planVersion,
  }) {
    return _updateScheduleTotals(
      'Failed to refresh workout plan schedule totals',
      () async {
        final weekWhere = WhereBuilder()
          ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, workoutPlanId)
          ..and(WorkoutPlanWeekColumns.planVersion.equal, planVersion);
        final dayWhere = WhereBuilder()
          ..and(WorkoutPlanDayColumns.workoutPlanId.equal, workoutPlanId)
          ..and(WorkoutPlanDayColumns.planVersion.equal, planVersion);
        final workoutWhere = WhereBuilder()
          ..and(WorkoutPlanWorkoutColumns.workoutPlanId.equal, workoutPlanId)
          ..and(WorkoutPlanWorkoutColumns.planVersion.equal, planVersion);
        final weeks = await _weekDao.selectMany(
          where: weekWhere.where,
          whereArgs: weekWhere.args,
          trx: txn,
        );
        final hasMovingWeeks = weeks.any((w) => w.scheduleMode.isMoving);
        final days = hasMovingWeeks
            ? await _dayDao.selectMany(
                where: dayWhere.where,
                whereArgs: dayWhere.args,
                trx: txn,
              )
            : const <WorkoutPlanDay>[];
        final planWorkouts = hasMovingWeeks
            ? await _planWorkoutDao.selectMany(
                where: workoutWhere.where,
                whereArgs: workoutWhere.args,
                trx: txn,
              )
            : const <WorkoutPlanWorkout>[];
        final totals = WorkoutPlanScheduleUtils.computeVersionRequiredTotals(
          weeks: weeks,
          days: days,
          planWorkouts: planWorkouts,
        );

        await txn.rawUpdate(
          '''
        UPDATE ${WorkoutPlan.table}
        SET ${WorkoutPlanColumns.totalWeeks.value} = ?,
            ${WorkoutPlanColumns.totalDays.value} = ?,
            ${WorkoutPlanColumns.totalWorkouts.value} = ?,
            ${WorkoutPlanColumns.updatedAt.value} = ?
        WHERE ${WorkoutPlanColumns.id.equal}
          AND ${WorkoutPlanColumns.version.equal}
        ''',
          [
            totals.totalWeeks,
            totals.totalDays,
            totals.totalWorkouts,
            DateUtilities.getNowUtcUnix(),
            workoutPlanId,
            planVersion,
          ],
        );
      },
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _refreshWeekScheduleTotals(
    Transaction txn, {
    required int workoutPlanWeekId,
  }) {
    return _updateScheduleTotals(
      'Failed to update workout plan week totals',
      () async {
        final days = await _dayDao.selectMany(
          where: WorkoutPlanDayColumns.workoutPlanWeekId.equal,
          whereArgs: [workoutPlanWeekId],
          trx: txn,
        );
        final planWorkouts = await _planWorkoutDao.selectMany(
          where: WorkoutPlanWorkoutColumns.workoutPlanWeekId.equal,
          whereArgs: [workoutPlanWeekId],
          trx: txn,
        );
        final summaries = WorkoutPlanScheduleUtils.buildRequiredDaySummaries(
          days,
          planWorkouts,
        );
        final totals = WorkoutPlanScheduleUtils.computeTemplateRequiredTotals(
          summaries,
        );

        final now = DateUtilities.getNowUtcUnix();
        await txn.rawUpdate(
          '''
        UPDATE ${WorkoutPlanWeek.table}
        SET ${WorkoutPlanWeekColumns.totalDays.value} = ?,
            ${WorkoutPlanWeekColumns.totalWorkouts.value} = ?,
            ${WorkoutPlanWeekColumns.updatedAt.value} = ?
        WHERE ${WorkoutPlanWeekColumns.id.equal}
        ''',
          [totals.totalDays, totals.totalWorkouts, now, workoutPlanWeekId],
        );
      },
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _refreshDayWorkoutsTotal(
    Transaction txn, {
    required int workoutPlanDayId,
  }) {
    return _updateScheduleTotals(
      'Failed to update workout plan day totals',
      () async {
        final where = WhereBuilder()
          ..and(
            WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
            workoutPlanDayId,
          );
        final totalWorkouts = await _planWorkoutDao.count(
          where: where.where,
          whereArgs: where.args,
          trx: txn,
        );

        final now = DateUtilities.getNowUtcUnix();
        await txn.rawUpdate(
          '''
        UPDATE ${WorkoutPlanDay.table}
        SET ${WorkoutPlanDayColumns.totalWorkouts.value} = ?,
            ${WorkoutPlanDayColumns.updatedAt.value} = ?
        WHERE ${WorkoutPlanDayColumns.id.equal}
        ''',
          [totalWorkouts, now, workoutPlanDayId],
        );
      },
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _updateScheduleTotals(
    String failureDescription,
    Future<void> Function() update,
  ) async {
    try {
      await update();
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failureDescription, error, stackTrace);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }
}
