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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/model.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/dates.dart';
import '../../utils/where_builder.dart';
import 'inputs/page_request.dart';

const int kMaxSqlVariables = 900;
final _logger = Logger('Repository Helpers');

/// Validates non-negative [offset] and positive [limit] and returns a
/// [PageRequest], or a typed [ServiceError] using [invalidInputType].
Result<PageRequest, ServiceError<E>> validatePageRequest<E extends ErrorTypes>({
  required int limit,
  required int offset,
  required E invalidInputType,
}) {
  if (limit <= 0 || offset < 0) {
    return err(
      ServiceError(
        type: invalidInputType,
        description: 'Invalid pagination parameters',
      ),
    );
  }
  return ok(PageRequest(limit: limit, offset: offset));
}

/// Applies an inclusive local calendar-day range filter on [column] to [query].
void applyDateRangeFilter(
  WhereBuilder query,
  Columns column,
  (DateTime, DateTime)? dateRange,
) {
  if (dateRange == null) return;
  final (start, end) = dateRange;
  final startOfDay = DateTime(start.year, start.month, start.day, 0, 0, 0);
  final endOfDay = DateTime(end.year, end.month, end.day, 23, 59, 59);
  query
    ..and(column.greaterThanOrEqual, DateUtilities.getDateUnix(startOfDay))
    ..and(column.lessThanOrEqual, DateUtilities.getDateUnix(endOfDay));
}

/// Runs [action] inside a `Result`-aware SQLite transaction on [dao],
/// catching unexpected exceptions, logging them via [logger], and mapping
/// them to a [ServiceError] with [failureType] and [failureDescription].
Future<Result<T, ServiceError<E>>>
runResultTransaction<T, E extends ErrorTypes>({
  required Dao<dynamic> dao,
  required Logger logger,
  required E failureType,
  required String failureDescription,
  required Future<Result<T, ServiceError<E>>> Function(Transaction txn) action,
  bool? exclusive,
  String? logMessage,
}) async {
  try {
    return await dao.startTransaction<Result<T, ServiceError<E>>>(
      action,
      exclusive: exclusive,
    );
  } catch (error, stackTrace) {
    logger.severe(logMessage ?? failureDescription, error, stackTrace);
    return err(
      ServiceError(type: failureType, description: failureDescription),
    );
  }
}

/// Fetches a paginated slice of rows and its total matching count, skipping
/// the `COUNT(*)` query when [pagination] is `null`, on the first page when
/// fewer rows than [PageRequest.limit] are returned, or on a non-empty partial
/// final page where `offset + rows.length` is exact.
Future<Result<(List<T>, int), ServiceError<E>>>
fetchPaginatedWithTotal<T extends Model, E extends ErrorTypes>({
  required E failureType,
  E? invalidInputType,
  required Dao<T> dao,
  PageRequest? pagination,
  String? where,
  List<Object?>? whereArgs,
  List<String>? orderBy,
  Transaction? trx,
  int? isolateDecodeThreshold,
}) async {
  try {
    if (pagination == null) {
      final rows = await dao.selectMany(
        where: where,
        whereArgs: whereArgs,
        orderBy: orderBy,
        trx: trx,
        isolateDecodeThreshold: isolateDecodeThreshold,
      );
      return ok((rows, rows.length));
    }

    if (pagination.limit <= 0 || pagination.offset < 0) {
      return err(
        ServiceError(
          type: invalidInputType ?? failureType,
          description: 'Invalid pagination parameters',
        ),
      );
    }

    final rows = await dao.selectMany(
      limit: pagination.limit,
      offset: pagination.offset,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      trx: trx,
      isolateDecodeThreshold: isolateDecodeThreshold,
    );
    if (rows.length < pagination.limit &&
        (pagination.offset == 0 || rows.isNotEmpty)) {
      return ok((rows, pagination.offset + rows.length));
    }
    final total = await dao.count(where: where, whereArgs: whereArgs, trx: trx);
    return ok((rows, total));
  } catch (error, stackTrace) {
    _logger.severe('Failed to fetch page', error, stackTrace);
    return err(
      ServiceError(type: failureType, description: 'Failed to fetch page'),
    );
  }
}

/// Queries rows matching [values] on [column] in chunks up to
/// [kMaxSqlVariables] so empty inputs and large ID lists stay safe for SQLite.
Future<Result<List<T>, ServiceError<E>>>
selectManyInChunks<T extends Model, E extends ErrorTypes>({
  required E failureType,
  required Dao<T> dao,
  required Columns column,
  required Iterable<Object> values,
  List<String>? orderBy,
  Transaction? trx,
  int? isolateDecodeThreshold,
}) async {
  try {
    final valueList = values.toSet().toList();
    if (valueList.isEmpty) {
      return ok(<T>[]);
    }

    final results = <T>[];
    for (int i = 0; i < valueList.length; i += kMaxSqlVariables) {
      final end = i + kMaxSqlVariables < valueList.length
          ? i + kMaxSqlVariables
          : valueList.length;
      final chunk = valueList.sublist(i, end);
      final rows = await dao.selectMany(
        where: column.inList(chunk.length),
        whereArgs: chunk,
        orderBy: orderBy,
        trx: trx,
        isolateDecodeThreshold: isolateDecodeThreshold,
      );
      results.addAll(rows);
    }
    return ok(results);
  } catch (error, stackTrace) {
    _logger.severe('Failed to load matching rows', error, stackTrace);
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load matching rows',
      ),
    );
  }
}

int _savepointCounter = 0;
final RegExp _validSavepointPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

Future<void> _rollbackAndReleaseSavepoint(
  Transaction transaction,
  String sp,
) async {
  var rolledBack = false;
  try {
    await transaction.execute('ROLLBACK TO SAVEPOINT $sp');
    rolledBack = true;
  } catch (_) {
    // Preserve the original failure if the transaction is already aborted.
  }
  if (rolledBack) {
    try {
      await transaction.execute('RELEASE SAVEPOINT $sp');
    } catch (_) {
      // Preserve the original failure if the savepoint no longer exists.
    }
  }
}

/// Runs [action] inside a `SAVEPOINT` when [transaction] is provided, or
/// inside a new transaction on [dao] otherwise. Rolls back on either an `err`
/// result or a thrown exception.
Future<Result<T, ServiceError<E>>>
runInTransactionOrSavepoint<T, E extends ErrorTypes>({
  required Dao<dynamic> dao,
  required String savepoint,
  required Future<Result<T, ServiceError<E>>> Function(Transaction txn) action,
  Transaction? transaction,
}) async {
  if (!_validSavepointPattern.hasMatch(savepoint)) {
    throw ArgumentError.value(
      savepoint,
      'savepoint',
      'Invalid SQLite savepoint identifier',
    );
  }
  if (transaction == null) {
    return dao.startTransaction(action);
  }
  final sp = '${savepoint}_${++_savepointCounter}';
  await transaction.execute('SAVEPOINT $sp');
  final Result<T, ServiceError<E>> result;
  try {
    result = await dao.databaseHelper.runWithActiveTransactionZoneIfNeeded(
      () => action(transaction),
    );
  } catch (_) {
    await _rollbackAndReleaseSavepoint(transaction, sp);
    rethrow;
  }
  if (result.isErr()) {
    await _rollbackAndReleaseSavepoint(transaction, sp);
    return result;
  }
  await transaction.execute('RELEASE SAVEPOINT $sp');
  return result;
}

/// Deletes rows matching [values] on [column] in chunks up to
/// [kMaxSqlVariables], returning the total number of deleted rows.
Future<Result<int, ServiceError<E>>>
deleteManyInChunks<T extends Model, E extends ErrorTypes>({
  required E failureType,
  required Dao<T> dao,
  required Columns column,
  required Iterable<int> values,
  required Transaction trx,
}) async {
  try {
    final valueList = values.toSet().toList();
    if (valueList.isEmpty) {
      return ok(0);
    }

    int totalDeleted = 0;
    for (int i = 0; i < valueList.length; i += kMaxSqlVariables) {
      final end = i + kMaxSqlVariables < valueList.length
          ? i + kMaxSqlVariables
          : valueList.length;
      final chunk = valueList.sublist(i, end);
      totalDeleted += await dao.deleteMany(
        where: column.inList(chunk.length),
        whereArgs: chunk,
        trx: trx,
      );
    }
    return ok(totalDeleted);
  } catch (error, stackTrace) {
    _logger.severe('Failed to delete matching rows', error, stackTrace);
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to delete matching rows',
      ),
    );
  }
}

/// Resolves a unique name for a duplicated entity inside an active [trx].
///
/// When [requestedName] is non-empty after trimming, rejects collisions with
/// [SingleErrorTypes.invalidInput]. When omitted or blank, generates
/// `"(Duplicated) <sourceName>"` and auto-numbers (`"(Duplicated 2) ..."`, etc.)
/// until an unused name is found.
Future<Result<String, ServiceError<SingleErrorTypes>>>
resolveDuplicateName<T extends Model>({
  required Dao<T> dao,
  required Columns nameColumn,
  required String sourceName,
  required String entityLabel,
  String? requestedName,
  required Transaction trx,
}) async {
  try {
    Future<bool> nameExists(String value) async =>
        await dao.count(where: nameColumn.equal, whereArgs: [value], trx: trx) >
        0;

    final trimmedName = requestedName?.trim();
    if (trimmedName != null && trimmedName.isNotEmpty) {
      if (await nameExists(trimmedName)) {
        return err(
          ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'A $entityLabel with this name already exists',
          ),
        );
      }
      return ok(trimmedName);
    }

    final firstCandidate = '(Duplicated) $sourceName';
    if (!await nameExists(firstCandidate)) {
      return ok(firstCandidate);
    }

    final suffixEnding = ') $sourceName';
    const prefix = '(Duplicated ';
    final rangeWhere = WhereBuilder()
      ..and(nameColumn.greaterThanOrEqual, prefix)
      ..and(nameColumn.lessThan, '(Duplicated!');
    final existingNames = await dao.selectStringColumn(
      column: nameColumn,
      where:
          '${rangeWhere.where} AND (substr(${nameColumn.value}, -length(?)) = ?)',
      whereArgs: [...?rangeWhere.args, suffixEnding, suffixEnding],
      trx: trx,
    );
    final usedSuffixes = <int>{};
    for (final existing in existingNames) {
      if (!existing.startsWith(prefix) || !existing.endsWith(suffixEnding)) {
        continue;
      }
      final numPart = existing.substring(
        prefix.length,
        existing.length - suffixEnding.length,
      );
      final parsed = int.tryParse(numPart);
      if (parsed != null && parsed >= 2 && parsed.toString() == numPart) {
        usedSuffixes.add(parsed);
      }
    }
    var suffix = 2;
    while (usedSuffixes.contains(suffix)) {
      suffix++;
    }
    return ok('(Duplicated $suffix) $sourceName');
  } catch (error, stackTrace) {
    _logger.severe(
      'Failed to resolve duplicate $entityLabel name',
      error,
      stackTrace,
    );
    return err(
      ServiceError(
        type: SingleErrorTypes.operationFailure,
        description: 'Failed to resolve duplicate $entityLabel name',
      ),
    );
  }
}
