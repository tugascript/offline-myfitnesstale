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

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

import '../../models/sqlite/backup_config_model.dart';

abstract interface class BackupSchedulerClient {
  Future<void> syncSchedule({
    required bool enabled,
    required int intervalHours,
    required int earliestBeginSeconds,
    required bool requiresNetwork,
    required bool requiresUnmetered,
    int? lastCompletedAt,
  });

  Future<void> cancelSchedule();

  Future<void> recordLastCompletedAt(int unixSeconds) async {}

  Future<bool> tryAcquireExecutionLock();

  Future<void> releaseExecutionLock();
}

final class _MethodChannelBackupSchedulerClient
    implements BackupSchedulerClient {
  static const _schedulerChannel = MethodChannel(
    'myfitnesstale/backup_scheduler',
  );
  static const _lockChannel = MethodChannel(
    'myfitnesstale/backup_execution_lock',
  );

  const _MethodChannelBackupSchedulerClient();

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int intervalHours,
    required int earliestBeginSeconds,
    required bool requiresNetwork,
    required bool requiresUnmetered,
    int? lastCompletedAt,
  }) => _schedulerChannel.invokeMethod<void>('syncSchedule', <String, dynamic>{
    'enabled': enabled,
    'intervalHours': intervalHours,
    'intervalSeconds': intervalHours * 3600,
    'earliestBeginSeconds': earliestBeginSeconds,
    'requiresNetwork': requiresNetwork,
    'requiresUnmetered': requiresUnmetered,
    'lastCompletedAt': ?lastCompletedAt,
  });

  @override
  Future<void> cancelSchedule() =>
      _schedulerChannel.invokeMethod<void>('cancelSchedule');

  @override
  Future<void> recordLastCompletedAt(int unixSeconds) =>
      _schedulerChannel.invokeMethod<void>(
        'recordLastCompletedAt',
        <String, dynamic>{'lastCompletedAt': unixSeconds},
      );

  @override
  Future<bool> tryAcquireExecutionLock() async =>
      await _lockChannel.invokeMethod<bool>('tryAcquire') ?? false;

  @override
  Future<void> releaseExecutionLock() =>
      _lockChannel.invokeMethod<void>('release');
}

final class _NoOpBackupSchedulerClient implements BackupSchedulerClient {
  const _NoOpBackupSchedulerClient();

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int intervalHours,
    required int earliestBeginSeconds,
    required bool requiresNetwork,
    required bool requiresUnmetered,
    int? lastCompletedAt,
  }) async {}

  @override
  Future<void> cancelSchedule() async {}

  @override
  Future<void> recordLastCompletedAt(int unixSeconds) async {}

  @override
  Future<bool> tryAcquireExecutionLock() async => true;

  @override
  Future<void> releaseExecutionLock() async {}
}

final class BackupSchedulerService {
  static final Logger _logger = Logger('BackupSchedulerService');

  final BackupSchedulerClient _client;

  BackupSchedulerService({BackupSchedulerClient? client})
    : _client =
          client ??
          (Platform.isAndroid || Platform.isIOS
              ? const _MethodChannelBackupSchedulerClient()
              : const _NoOpBackupSchedulerClient());

  factory BackupSchedulerService.create({BackupSchedulerClient? client}) =>
      BackupSchedulerService(client: client);

  Future<void> syncSchedule(
    BackupConfig config, {
    int? earliestBeginSecondsOverride,
    int? lastCompletedAt,
  }) async {
    if (!config.backupsOn) {
      await cancelSchedule();
      return;
    }
    final requiresNetwork = config.provider.isCloudProvider;
    final intervalHours = config.schedule.interval.inHours;
    final requiresUnmetered = requiresNetwork && config.wifiOnly;
    try {
      await _client.syncSchedule(
        enabled: true,
        intervalHours: intervalHours,
        earliestBeginSeconds:
            earliestBeginSecondsOverride ?? config.schedule.intervalSeconds,
        requiresNetwork: requiresNetwork,
        requiresUnmetered: requiresUnmetered,
        lastCompletedAt: lastCompletedAt,
      );
      _logger.info(
        () =>
            'Synced backup schedule: provider=${config.provider.value} '
            'intervalHours=$intervalHours '
            'requiresNetwork=$requiresNetwork '
            'requiresUnmetered=$requiresUnmetered',
      );
    } on MissingPluginException {
      // Ignore in test environments.
    } catch (e, st) {
      _logger.warning(
        () =>
            'Failed to sync backup schedule: provider=${config.provider.value}',
        e,
        st,
      );
      rethrow;
    }
  }

  Future<void> recordLastCompletedAt(int unixSeconds) async {
    try {
      await _client.recordLastCompletedAt(unixSeconds);
    } on MissingPluginException {
      // Ignore in test environments.
    } catch (e, st) {
      _logger.warning('Failed to record last completed backup time', e, st);
    }
  }

  Future<void> cancelSchedule() async {
    try {
      await _client.cancelSchedule();
    } on MissingPluginException {
      // Ignore in test environments.
    } catch (e, st) {
      _logger.warning('Failed to cancel backup schedule', e, st);
      rethrow;
    }
  }

  Future<bool> tryAcquireExecutionLock() => _guardLock(
    _client.tryAcquireExecutionLock,
    fallback: true,
    onErrorResult: false,
    message: 'Failed to acquire backup execution lock',
  );

  Future<void> releaseExecutionLock() => _guardLock(
    _client.releaseExecutionLock,
    fallback: null,
    onErrorResult: null,
    message: 'Failed to release backup execution lock',
  );

  Future<T> _guardLock<T>(
    Future<T> Function() action, {
    required T fallback,
    required T onErrorResult,
    required String message,
  }) async {
    try {
      return await action();
    } on MissingPluginException {
      return fallback;
    } on PlatformException catch (e, st) {
      _logger.warning(message, e, st);
      return onErrorResult;
    }
  }
}
