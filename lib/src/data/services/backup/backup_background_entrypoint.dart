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

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';

import '../../repositories/backup/backup_repository.dart';
import '../../utils/enums.dart';
import '../diagnostics/local_crash_log_service.dart';
import '../sqlite/database_helper.dart';

const MethodChannel _workerCallbackChannel = MethodChannel(
  'myfitnesstale/backup_worker_callback',
);

String _workerOutcomeFor(ScheduledBackupRunOutcome outcome) =>
    switch (outcome) {
      ScheduledBackupRunOutcome.completed ||
      ScheduledBackupRunOutcome.notDue ||
      ScheduledBackupRunOutcome.disabled ||
      ScheduledBackupRunOutcome.alreadyRunning ||
      ScheduledBackupRunOutcome.cooldownActive => 'success',
      ScheduledBackupRunOutcome.deferredWifi ||
      ScheduledBackupRunOutcome.deferredOffline => 'retry',
    };

bool _backgroundLoggingInitialized = false;

@pragma('vm:entry-point')
Future<void> runScheduledBackupEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!_backgroundLoggingInitialized) {
    _backgroundLoggingInitialized = true;
    Logger.root.level = Level.INFO;
    Logger.root.onRecord.listen((record) {
      debugPrint(
        '${record.level.name}: ${record.time}: ${record.loggerName}: ${record.message}',
      );
    });
  }
  final logger = Logger('ScheduledBackupEntrypoint');
  final crashLogService = LocalCrashLogService.create();
  var outcome = 'failure';
  BackupRepository? repository;

  try {
    await DatabaseHelper().initialize();
    repository = BackupRepository.create();
    final result = await repository.runScheduledBackupIfDue(
      isBackground: true,
      nativeLockAlreadyHeld: true,
    );
    if (result.isOk()) {
      outcome = _workerOutcomeFor(result.value.outcome);
    } else {
      outcome = switch (result.error.type) {
        BackupErrorCode.wifiRequired ||
        BackupErrorCode.networkError ||
        BackupErrorCode.unknown => 'retry',
        BackupErrorCode.authRequired ||
        BackupErrorCode.folderAccessLost ||
        BackupErrorCode.icloudUnavailable ||
        BackupErrorCode.storageFull ||
        BackupErrorCode.passkeyMissing ||
        BackupErrorCode.invalidInput => 'failure',
      };
    }
  } catch (e, st) {
    logger.severe('Scheduled backup background entrypoint failed', e, st);
    await crashLogService.recordError(e, st, source: 'scheduled_backup');
    outcome = 'retry';
  } finally {
    repository?.dispose();
    try {
      await _workerCallbackChannel.invokeMethod<void>('complete', {
        'outcome': outcome,
      });
    } catch (_) {
      // Host engine may already be tearing down on expiration.
    }
  }
}
