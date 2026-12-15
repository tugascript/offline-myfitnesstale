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
  });

  Future<void> cancelSchedule();

  Future<bool> tryAcquireExecutionLock();

  Future<void> releaseExecutionLock();
}

final class _MethodChannelBackupSchedulerClient
    implements BackupSchedulerClient {
  static const MethodChannel _schedulerChannel = MethodChannel(
    'myfitnesstale/backup_scheduler',
  );
  static const MethodChannel _lockChannel = MethodChannel(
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
  }) async {
    await _schedulerChannel.invokeMethod<void>(
      'syncSchedule',
      <String, dynamic>{
        'enabled': enabled,
        'intervalHours': intervalHours,
        'earliestBeginSeconds': earliestBeginSeconds,
        'requiresNetwork': requiresNetwork,
        'requiresUnmetered': requiresUnmetered,
      },
    );
  }

  @override
  Future<void> cancelSchedule() async {
    await _schedulerChannel.invokeMethod<void>('cancelSchedule');
  }

  @override
  Future<bool> tryAcquireExecutionLock() async {
    return await _lockChannel.invokeMethod<bool>('tryAcquire') ?? true;
  }

  @override
  Future<void> releaseExecutionLock() async {
    await _lockChannel.invokeMethod<void>('release');
  }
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
  }) async {}

  @override
  Future<void> cancelSchedule() async {}

  @override
  Future<bool> tryAcquireExecutionLock() async => true;

  @override
  Future<void> releaseExecutionLock() async {}
}

final class BackupSchedulerService {
  static final Logger _logger = Logger('BackupSchedulerService');

  final BackupSchedulerClient _client;

  BackupSchedulerService({BackupSchedulerClient? client})
    : _client = client ?? _defaultClient();

  factory BackupSchedulerService.create({BackupSchedulerClient? client}) =>
      BackupSchedulerService(client: client);

  static BackupSchedulerClient _defaultClient() {
    if (Platform.isAndroid || Platform.isIOS) {
      return const _MethodChannelBackupSchedulerClient();
    }
    return const _NoOpBackupSchedulerClient();
  }

  Future<void> syncSchedule(BackupConfig config) async {
    if (!config.backupsOn) {
      await cancelSchedule();
      return;
    }
    final requiresNetwork = config.provider.isCloudProvider;
    await _client.syncSchedule(
      enabled: true,
      intervalHours: config.schedule.interval.inHours,
      earliestBeginSeconds: config.schedule.intervalSeconds,
      requiresNetwork: requiresNetwork,
      requiresUnmetered: requiresNetwork && config.wifiOnly,
    );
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

  Future<bool> tryAcquireExecutionLock() async {
    try {
      return await _client.tryAcquireExecutionLock();
    } on MissingPluginException {
      return true;
    } on PlatformException catch (e, st) {
      _logger.warning('Failed to acquire backup execution lock', e, st);
      return false;
    }
  }

  Future<void> releaseExecutionLock() async {
    try {
      await _client.releaseExecutionLock();
    } on MissingPluginException {
      // Ignore in test environments.
    } on PlatformException catch (e, st) {
      _logger.warning('Failed to release backup execution lock', e, st);
    }
  }
}
