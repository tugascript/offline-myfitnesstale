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

import 'dart:math';

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/food_model.dart';
import '../../models/sqlite/food_portion_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/sqlite/editor_draft_dao.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/isolate_mapper.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/food_dto.dart';
import './inputs/food_input.dart';
import 'inputs/food_portion_input.dart';

final class FoodRepository implements Repository {
  final Dao<Food> _foodDao;
  final Dao<FoodPortion> _portionDao;
  final EditorDraftDao _editorDraftDao;

  final Logger _logger = Logger('Food Repository');

  FoodRepository({
    required this._foodDao,
    required this._portionDao,
    EditorDraftDao? editorDraftDao,
  }) : _editorDraftDao = editorDraftDao ?? EditorDraftDao();

  factory FoodRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return FoodRepository(
      foodDao: Dao<Food>(
        databaseHelper: helper,
        tableName: Food.table,
        fromMap: Food.fromMap,
      ),
      portionDao: Dao<FoodPortion>(
        databaseHelper: helper,
        tableName: FoodPortion.table,
        fromMap: FoodPortion.fromMap,
      ),
      editorDraftDao: EditorDraftDao(helper),
    );
  }

  Food _toFoodModel(FoodInput input, CreatedBy createdBy) => Food.create(
    name: input.name,
    category: input.category,
    brand: input.brand.value,
    barcode: input.barcode.value,
    servingSizeBaseGrams: input.servingSizeBaseGrams,
    caloriesBase: input.caloriesBase,
    proteinBase: input.proteinBase,
    carbsBase: input.carbsBase,
    fatBase: input.fatBase,
    fiberBase: input.fiberBase.value,
    sodiumBase: input.sodiumBase.value,
    micros: input.micros.value?.nonEmptyOrNull,
    isFavorite: input.isFavorite,
    createdBy: createdBy,
  );

  Future<Result<FoodDto, ServiceError<SingleErrorTypes>>> createFood(
    FoodInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    _logger.info('Creating food ${input.name}');
    try {
      final food = _toFoodModel(input, createdBy);
      final hasDraftScope = draftScope != null && draftScope.isNotEmpty;

      if (input.portions.isEmpty && !hasDraftScope) {
        _logger.info("No portions provided, creating food without portions");
        final int foodId = await _foodDao.insert(food);
        return ok(FoodDto.fromModel(food.copyWith(id: Nullable(foodId))));
      }

      final FoodDto createdDto = await _foodDao.startTransaction((txn) async {
        final int foodId = await _foodDao.insert(food, txn);
        List<FoodPortionDto> portionDtos = const [];
        if (input.portions.isNotEmpty) {
          final portions = [
            for (final portionInput in input.portions)
              FoodPortion.create(
                foodId: foodId,
                portionName: portionInput.portionName,
                gramWeight: portionInput.gramWeight,
              ),
          ];
          final portionIds = await _portionDao.insertManyReturningIds(
            portions,
            txn,
          );
          portionDtos = [
            for (int i = 0; i < portions.length; i++)
              FoodPortionDto.fromModel(
                portions[i].copyWith(id: Nullable(portionIds[i])),
              ),
          ];
        }
        if (hasDraftScope) {
          await _editorDraftDao.delete(draftScope, txn);
        }

        return FoodDto.fromModel(
          food.copyWith(id: Nullable(foodId)),
          portions: portionDtos,
        );
      });

      _logger.info('Created food with id ${createdDto.id}');
      return ok(createdDto);
    } catch (e) {
      _logger.severe('Failed to create food', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create food',
        ),
      );
    }
  }

  Future<Result<FoodDto, ServiceError<SingleErrorTypes>>> getFood(
    int id,
  ) async {
    _logger.info('Getting food with id $id');
    try {
      final Food? food = await _foodDao.selectOne(id);
      if (food == null) {
        _logger.warning('Food not found with id $id');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Food not found',
          ),
        );
      }

      final List<FoodPortion> portions = await _portionDao.selectMany(
        where: FoodPortionColumns.foodId.equal,
        whereArgs: [id],
        orderBy: [FoodPortionColumns.portionName.orderAsc],
      );
      final List<FoodPortionDto> portionDtos = portions
          .map((p) => FoodPortionDto.fromModel(p))
          .toList();

      return ok(FoodDto.fromModel(food, portions: portionDtos));
    } catch (e) {
      _logger.severe('Failed to get food with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get food',
        ),
      );
    }
  }

  Future<Result<List<FoodDto>, ServiceError<OperationErrorTypes>>> createFoods(
    List<FoodInput> inputs, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) async {
    if (inputs.isEmpty) return ok(const []);
    _logger.info(() => 'Creating ${inputs.length} foods...');
    try {
      Future<Result<List<FoodDto>, ServiceError<OperationErrorTypes>>> create(
        Transaction txn,
      ) async {
        try {
          final foodModels = [
            for (final input in inputs) _toFoodModel(input, createdBy),
          ];
          final foodIds = await _foodDao.insertManyReturningIds(
            foodModels,
            txn,
          );

          final allPortions = <FoodPortion>[];
          final portionRanges = <({int start, int length})>[];
          for (var i = 0; i < inputs.length; i++) {
            final start = allPortions.length;
            final foodId = foodIds[i];
            for (final portionInput in inputs[i].portions) {
              allPortions.add(
                FoodPortion.create(
                  foodId: foodId,
                  portionName: portionInput.portionName,
                  gramWeight: portionInput.gramWeight,
                ),
              );
            }
            portionRanges.add((
              start: start,
              length: allPortions.length - start,
            ));
          }

          final portionIds = allPortions.isNotEmpty
              ? await _portionDao.insertManyReturningIds(allPortions, txn)
              : const <int>[];

          final created = <FoodDto>[
            for (var i = 0; i < inputs.length; i++)
              FoodDto.fromModel(
                foodModels[i].copyWith(id: Nullable(foodIds[i])),
                portions: [
                  for (
                    var j = portionRanges[i].start;
                    j < portionRanges[i].start + portionRanges[i].length;
                    j++
                  )
                    FoodPortionDto.fromModel(
                      allPortions[j].copyWith(id: Nullable(portionIds[j])),
                    ),
                ],
              ),
          ];
          return ok(created);
        } catch (e, st) {
          _logger.severe('Failed to create foods', e, st);
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Failed to create foods',
            ),
          );
        }
      }

      return await runInTransactionOrSavepoint(
        dao: _foodDao,
        savepoint: 'mft_create_foods',
        transaction: transaction,
        action: create,
      );
    } catch (e, st) {
      _logger.severe('Failed to create foods', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create foods',
        ),
      );
    }
  }

  Future<Result<Map<String, FoodDto>, ServiceError<OperationErrorTypes>>>
  getFoodsByNames(Set<String> names, {Transaction? transaction}) async {
    if (names.isEmpty) return ok(const {});
    try {
      final result = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _foodDao,
        column: FoodColumns.name,
        values: names,
        orderBy: [FoodColumns.id.orderAsc],
        trx: transaction,
      );
      if (result.isErr()) return err(result.error);
      final foods = result.value;
      final portionsResult = await _loadPortionsByFoodIds([
        for (final f in foods)
          if (f.id != null) f.id!,
      ], trx: transaction);
      if (portionsResult.isErr()) return err(portionsResult.error);
      final portionsByFoodId = portionsResult.value;
      final byName = <String, FoodDto>{};
      for (final food in foods) {
        byName.putIfAbsent(
          food.name,
          () => FoodDto.fromModel(
            food,
            portions: portionsByFoodId[food.id] ?? const [],
          ),
        );
      }
      return ok(byName);
    } catch (e, st) {
      _logger.severe('Failed to load foods by names', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load foods',
        ),
      );
    }
  }

  Future<
    Result<Map<int, List<FoodPortionDto>>, ServiceError<OperationErrorTypes>>
  >
  _loadPortionsByFoodIds(List<int> foodIds, {Transaction? trx}) async {
    if (foodIds.isEmpty) return ok(const {});
    final portionsResult = await selectManyInChunks(
      failureType: OperationErrorTypes.operationFailure,
      dao: _portionDao,
      column: FoodPortionColumns.foodId,
      values: foodIds,
      orderBy: [FoodPortionColumns.portionName.orderAsc],
      trx: trx,
    );
    if (portionsResult.isErr()) return err(portionsResult.error);

    final grouped = <int, List<FoodPortionDto>>{};
    for (final portion in portionsResult.value) {
      grouped
          .putIfAbsent(portion.foodId, () => [])
          .add(FoodPortionDto.fromModel(portion));
    }
    return ok(grouped);
  }

  Future<Result<PaginatedDto<FoodDto>, ServiceError<OperationErrorTypes>>>
  getFoods({
    String? name,
    FoodCategory? category,
    bool isFavorite = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting foods with name: $name, category: $category');
    final pageRequestResult = validatePageRequest(
      limit: limit,
      offset: offset,
      invalidInputType: OperationErrorTypes.invalidInput,
    );
    if (pageRequestResult.isErr()) return err(pageRequestResult.error);
    try {
      final where = WhereBuilder();
      final trimmedName = name?.trim();
      if (trimmedName != null && trimmedName.isNotEmpty) {
        where.and(FoodColumns.name.like, '%$trimmedName%');
      }
      if (category != null) {
        where.and(FoodColumns.category.equal, category.value);
      }
      if (isFavorite) {
        where.and(FoodColumns.isFavorite.equal, 1);
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _foodDao,
        pagination: pageRequestResult.value,
        where: where.where,
        whereArgs: where.args,
        orderBy: [FoodColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (List<Food> foods, int total) = pageResult.value;
      final portionsResult = await _loadPortionsByFoodIds([
        for (final f in foods)
          if (f.id != null) f.id!,
      ]);
      if (portionsResult.isErr()) return err(portionsResult.error);
      final portionsByFoodId = portionsResult.value;

      _logger.info('Retrieved ${foods.length} foods');
      return ok(
        PaginatedDto.mapData<FoodDto, Food>(
          data: foods,
          mapper: (food) => FoodDto.fromModel(
            food,
            portions: portionsByFoodId[food.id] ?? const [],
          ),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get foods', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get foods',
        ),
      );
    }
  }

  Future<Result<List<FoodDto>, ServiceError<OperationErrorTypes>>>
  getFoodsByIds(List<int> ids) async {
    final uniqueIds = ids.toSet().toList();
    if (uniqueIds.isEmpty) return ok(const []);
    _logger.info('Getting foods by ids: $uniqueIds');
    try {
      final foods = <Food>[];
      const chunkSize = kMaxSqlVariables;
      for (var i = 0; i < uniqueIds.length; i += chunkSize) {
        final chunk = uniqueIds.sublist(
          i,
          min(i + chunkSize, uniqueIds.length),
        );
        final rows = await _foodDao.selectMany(
          where: FoodColumns.id.inList(chunk.length),
          whereArgs: chunk,
          orderBy: [FoodColumns.name.orderCaseInsensitiveAsc],
        );
        foods.addAll(rows);
      }
      foods.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      final portionsResult = await _loadPortionsByFoodIds([
        for (final f in foods)
          if (f.id != null) f.id!,
      ]);
      if (portionsResult.isErr()) return err(portionsResult.error);
      final portionsByFoodId = portionsResult.value;

      return ok([
        for (final food in foods)
          FoodDto.fromModel(
            food,
            portions: portionsByFoodId[food.id] ?? const [],
          ),
      ]);
    } catch (e) {
      _logger.severe('Failed to get foods by ids', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get foods',
        ),
      );
    }
  }

  Future<Result<FoodDto, ServiceError<SingleErrorTypes>>> updateFood(
    int id,
    FoodInput input, {
    String? draftScope,
  }) async {
    _logger.info('Updating food with id $id');
    try {
      final hasDraftScope = draftScope != null && draftScope.isNotEmpty;
      final result = await _foodDao
          .startTransaction<Result<FoodDto, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final Food? existing = await _foodDao.selectOne(id, txn);
            if (existing == null) {
              _logger.warning('Food not found with id $id');
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Food not found',
                ),
              );
            }

            if (existing.createdBy == CreatedBy.system) {
              _logger.warning('Attempted to update machine-authored food $id');
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Cannot modify machine-authored food',
                ),
              );
            }

            final List<FoodPortion> currentPortions = await _portionDao
                .selectMany(
                  where: FoodPortionColumns.foodId.equal,
                  whereArgs: [id],
                  orderBy: [FoodPortionColumns.portionName.orderAsc],
                  trx: txn,
                );
            final Food updated = existing.copyWith(
              name: input.name,
              category: input.category,
              brand: input.brand,
              barcode: input.barcode,
              servingSizeBaseGrams: input.servingSizeBaseGrams,
              caloriesBase: input.caloriesBase,
              proteinBase: input.proteinBase,
              carbsBase: input.carbsBase,
              fatBase: input.fatBase,
              fiberBase: input.fiberBase,
              sodiumBase: input.sodiumBase,
              micros: Nullable(input.micros.value?.nonEmptyOrNull),
              isFavorite: input.isFavorite,
              updatedAt: DateUtilities.getNowUtcUnix(),
            );

            await _foodDao.update(updated, txn);

            final List<FoodPortionDto> portionDtos;
            if (_arePortionsEqual(currentPortions, input.portions)) {
              _logger.info('Portions are the same, only updating food');
              portionDtos = currentPortions
                  .map((p) => FoodPortionDto.fromModel(p))
                  .toList();
            } else {
              final syncResult = await _syncPortionsInPlace(
                foodId: id,
                currentPortions: currentPortions,
                newPortions: input.portions,
                txn: txn,
              );
              if (syncResult.isErr()) return err(syncResult.error);
              portionDtos = syncResult.value;
            }

            if (hasDraftScope) {
              await _editorDraftDao.delete(draftScope, txn);
            }

            return ok(FoodDto.fromModel(updated, portions: portionDtos));
          });

      if (result.isOk()) {
        _logger.info('Updated food with id $id');
      }
      return result;
    } catch (e) {
      _logger.severe('Failed to update food with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update food',
        ),
      );
    }
  }

  Future<Result<List<FoodPortionDto>, ServiceError<SingleErrorTypes>>>
  _syncPortionsInPlace({
    required int foodId,
    required List<FoodPortion> currentPortions,
    required List<FoodPortionInput> newPortions,
    required Transaction txn,
  }) async {
    try {
      final remainingExisting = [...currentPortions];
      final unmatchedInputs = <FoodPortionInput>[];
      final resultModels = <FoodPortion>[];

      // Pass 1: preserve exact (portionName, gramWeight) matches untouched.
      for (final input in newPortions) {
        final exactIndex = remainingExisting.indexWhere(
          (p) =>
              p.portionName == input.portionName &&
              p.gramWeight == input.gramWeight,
        );
        if (exactIndex != -1) {
          resultModels.add(remainingExisting.removeAt(exactIndex));
        } else {
          unmatchedInputs.add(input);
        }
      }

      // Pass 2: update matching portion names in place to keep portion IDs stable
      // for historical meal_log_items references (exact name, then case-insensitive).
      final toInsert = <FoodPortion>[];
      for (final input in unmatchedInputs) {
        var matchIndex = remainingExisting.indexWhere(
          (p) => p.portionName == input.portionName,
        );
        if (matchIndex == -1) {
          final lower = input.portionName.toLowerCase();
          matchIndex = remainingExisting.indexWhere(
            (p) => p.portionName.toLowerCase() == lower,
          );
        }
        if (matchIndex != -1) {
          final existing = remainingExisting.removeAt(matchIndex);
          final updated = existing.copyWith(
            portionName: input.portionName,
            gramWeight: input.gramWeight,
          );
          await _portionDao.update(updated, txn);
          resultModels.add(updated);
        } else {
          toInsert.add(
            FoodPortion.create(
              foodId: foodId,
              portionName: input.portionName,
              gramWeight: input.gramWeight,
            ),
          );
        }
      }

      // Delete only portions that were genuinely removed.
      for (final removed in remainingExisting) {
        final removedId = removed.id;
        if (removedId != null) {
          await _portionDao.deleteOne(removedId, txn);
        }
      }

      // Insert only genuinely new portions.
      if (toInsert.isNotEmpty) {
        final insertedIds = await _portionDao.insertManyReturningIds(
          toInsert,
          txn,
        );
        for (int i = 0; i < toInsert.length; i++) {
          resultModels.add(toInsert[i].copyWith(id: Nullable(insertedIds[i])));
        }
      }

      resultModels.sort((a, b) => a.portionName.compareTo(b.portionName));
      return ok(resultModels.map(FoodPortionDto.fromModel).toList());
    } catch (e) {
      _logger.severe('Failed to sync portions for food $foodId', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update food portions',
        ),
      );
    }
  }

  bool _arePortionsEqual(
    List<FoodPortion> currentPortions,
    List<FoodPortionInput> newPortions,
  ) {
    if (currentPortions.length != newPortions.length) {
      return false;
    }

    final sortedPortions = [...newPortions]
      ..sort((a, b) => a.portionName.compareTo(b.portionName));
    for (int i = 0; i < currentPortions.length; i++) {
      if (currentPortions[i].portionName != sortedPortions[i].portionName ||
          currentPortions[i].gramWeight != sortedPortions[i].gramWeight) {
        return false;
      }
    }

    return true;
  }

  Future<Result<FoodDto, ServiceError<SingleErrorTypes>>> toggleFavorite(
    int id,
  ) async {
    _logger.info('Toggling favorite for food with id $id');
    try {
      return await _foodDao.startTransaction<
        Result<FoodDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final Food? food = await _foodDao.selectOne(id, txn);
        if (food == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Food not found',
            ),
          );
        }

        final portions = await _portionDao.selectMany(
          where: FoodPortionColumns.foodId.equal,
          whereArgs: [id],
          orderBy: [FoodPortionColumns.portionName.orderAsc],
          trx: txn,
        );

        final updated = food.copyWith(
          isFavorite: !food.isFavorite,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _foodDao.update(updated, txn);

        return ok(
          FoodDto.fromModel(
            updated,
            portions: portions.map((p) => FoodPortionDto.fromModel(p)).toList(),
          ),
        );
      });
    } catch (e) {
      _logger.severe('Failed to toggle favorite for food with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to toggle favorite',
        ),
      );
    }
  }

  Future<Result<FoodDto, ServiceError<SingleErrorTypes>>> duplicateFood(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating food with id $id');
    try {
      return await _foodDao
          .startTransaction<Result<FoodDto, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final Food? source = await _foodDao.selectOne(id, txn);
            if (source == null) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Food not found',
                ),
              );
            }

            final resolvedNameResult = await resolveDuplicateName(
              dao: _foodDao,
              nameColumn: FoodColumns.name,
              sourceName: source.name,
              entityLabel: 'food',
              requestedName: name,
              trx: txn,
            );
            if (resolvedNameResult.isErr()) {
              return err(resolvedNameResult.error);
            }
            final resolvedName = resolvedNameResult.value;

            final sourcePortions = await _portionDao.selectMany(
              where: FoodPortionColumns.foodId.equal,
              whereArgs: [id],
              orderBy: [FoodPortionColumns.portionName.orderAsc],
              trx: txn,
            );

            final cloned = Food.create(
              name: resolvedName,
              category: source.category,
              brand: source.brand,
              barcode: null,
              servingSizeBaseGrams: source.servingSizeBaseGrams,
              caloriesBase: source.caloriesBase,
              proteinBase: source.proteinBase,
              carbsBase: source.carbsBase,
              fatBase: source.fatBase,
              fiberBase: source.fiberBase,
              sodiumBase: source.sodiumBase,
              micros: source.micros?.nonEmptyOrNull,
              isFavorite: false,
              createdBy: CreatedBy.user,
            );
            final int newId = await _foodDao.insert(cloned, txn);
            if (newId <= 0) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.operationFailure,
                  description: 'Failed to duplicate food',
                ),
              );
            }

            List<FoodPortionDto> portionDtos = const [];
            if (sourcePortions.isNotEmpty) {
              final clonedPortions = [
                for (final portion in sourcePortions)
                  FoodPortion.create(
                    foodId: newId,
                    portionName: portion.portionName,
                    gramWeight: portion.gramWeight,
                  ),
              ];
              final portionIds = await _portionDao.insertManyReturningIds(
                clonedPortions,
                txn,
              );
              portionDtos = [
                for (int i = 0; i < clonedPortions.length; i++)
                  FoodPortionDto.fromModel(
                    clonedPortions[i].copyWith(id: Nullable(portionIds[i])),
                  ),
              ];
            }

            return ok(
              FoodDto.fromModel(
                cloned.copyWith(id: Nullable(newId)),
                portions: portionDtos,
              ),
            );
          });
    } catch (e, st) {
      _logger.severe('Failed to duplicate food with id $id', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to duplicate food',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteFood(
    int id,
  ) async {
    _logger.info('Deleting food with id $id');
    try {
      final Food? food = await _foodDao.selectOne(id);
      if (food == null) {
        _logger.warning('Food not found with id $id');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Food not found',
          ),
        );
      }

      if (food.createdBy == CreatedBy.system) {
        _logger.warning('Attempted to delete machine-authored food $id');
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cannot delete machine-authored food',
          ),
        );
      }

      final bool deleted = await _foodDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Food not found',
          ),
        );
      }

      _logger.info('Deleted food with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete food with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete food',
        ),
      );
    }
  }
}
