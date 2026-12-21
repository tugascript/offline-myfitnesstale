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
import '../../services/sqlite/dao.dart' show Dao;
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/repository_helpers.dart';
import '../workouts/dtos/workout_dto.dart';
import './dtos/workout_plan_day_dto.dart';
import './dtos/workout_plan_dto.dart';
import './dtos/workout_plan_week_dto.dart';
import './dtos/workout_plan_workout_dto.dart';
import './inputs/workout_plan_day_batch_create_input.dart';
import './inputs/workout_plan_input.dart';
import './inputs/workout_plan_week_batch_create_input.dart';
import './utils/workout_plan_schedule_utils.dart';

typedef PreparedPlanWeekBlocks = ({
  List<List<WorkoutPlanDayBatchCreateInput>> sortedDaysPerWeek,
  List<({int totalDays, int totalWorkouts})> templateTotalsPerWeek,
  int totalWeeks,
  int totalDays,
  int totalWorkouts,
});

final class WorkoutPlanVersionStore {
  final Dao<WorkoutPlan> _workoutPlanDao;
  final Dao<WorkoutPlanWeek> _weekDao;
  final Dao<WorkoutPlanDay> _dayDao;
  final Dao<WorkoutPlanWorkout> _planWorkoutDao;
  final Dao<Workout> _workoutDao;
  final Logger _logger;

  WorkoutPlanVersionStore({
    required this._workoutPlanDao,
    required this._weekDao,
    required this._dayDao,
    required this._planWorkoutDao,
    required this._workoutDao,
    required this._logger,
  });

  Result<WorkoutPlanWeekScheduleMode, ServiceError<E>>
  resolveWeekScheduleMode<E extends ErrorTypes>({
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
  validateWeekBlock<E extends ErrorTypes>({
    required WorkoutPlanScheduleType planScheduleType,
    required WorkoutPlanWeekScheduleMode requestedMode,
    required int startWeek,
    required int endWeek,
    required Iterable<({bool isRestDay, bool isOptional})> days,
    required E invalidInputType,
  }) {
    final modeResult = resolveWeekScheduleMode(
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

  PreparedPlanWeekBlocks preparePlanWeekBlocks(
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
  insertPlanVersionTree(
    Transaction txn, {
    required WorkoutPlan plan,
    required int workoutPlanId,
    required int targetVersion,
    required List<WorkoutPlanWeekBatchCreateInput> sortedWeeks,
    required List<WorkoutPlanWeekScheduleMode> resolvedModes,
    required Map<int, WorkoutDto> workoutMap,
    PreparedPlanWeekBlocks? preparedBlocks,
  }) async {
    final prepared =
        preparedBlocks ?? preparePlanWeekBlocks(sortedWeeks, resolvedModes);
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

    final planWorkoutIds = await _planWorkoutDao.insertManyReturningIds(
      planWorkoutModels,
      txn,
    );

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
      PreparedPlanWeekBlocks? preparedBlocks;
      if (creation != null && workoutPlanId == 0) {
        final preValidation = _validateVersionWeeks(
          sortedWeeks,
          creation.scheduleType,
        );
        if (preValidation.isErr()) return err(preValidation.error);
        prevalidatedModes = preValidation.value;
        preparedBlocks = preparePlanWeekBlocks(sortedWeeks, prevalidatedModes);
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

        final tree = await insertPlanVersionTree(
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
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create workout plan version with weeks',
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

  Result<List<WorkoutPlanWeekScheduleMode>, ServiceError<SingleErrorTypes>>
  _validateVersionWeeks(
    List<WorkoutPlanWeekBatchCreateInput> sortedWeeks,
    WorkoutPlanScheduleType scheduleType,
  ) {
    final resolvedModes = <WorkoutPlanWeekScheduleMode>[];
    if (sortedWeeks.isNotEmpty && sortedWeeks.first.startWeek != 1) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Week blocks must start at Week 1',
        ),
      );
    }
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

      final blockValidation = validateWeekBlock(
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
}
