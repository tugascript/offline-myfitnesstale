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

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import './my_app.dart';
import './src/data/services/diagnostics/local_crash_log_service.dart';
import './src/data/services/notifications/local_notifications_service.dart';
import './src/data/services/sqlite/database_helper.dart';

export './src/data/services/backup/backup_background_entrypoint.dart'
    show runScheduledBackupEntrypoint;

Future<void> _initializeDatabase() async {
  try {
    Logger('Database').info('Initializing database...');
    await DatabaseHelper().initialize();
    Logger('Database').info('Database initialized successfully');
  } catch (e) {
    Logger('Database').severe('Failed to initialize database: $e');
    rethrow;
  }
}

Future<void> _initializeLocalNotifications(
  LocalNotificationsService service,
) async {
  try {
    Logger('Notifications').info('Initializing local notifications...');
    await service.initialize();
    Logger('Notifications').info('Local notifications initialized');
  } catch (e, stackTrace) {
    Logger('Notifications')
        .warning('Failed to initialize local notifications', e, stackTrace);
  }
}

bool _licensesRegistered = false;

void _registerBundledLicenses() {
  if (_licensesRegistered) return;
  _licensesRegistered = true;
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('THIRD_PARTY_LICENSES.md');
    yield LicenseEntryWithLineBreaks(const ['myfitnesstale_assets'], text);
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerBundledLicenses();

  final crashLogService = LocalCrashLogService.create();
  FlutterError.onError = (FlutterErrorDetails details) {
    final contextParts = <String>[
      if (details.library != null && details.library!.trim().isNotEmpty)
        details.library!.trim(),
      if (details.context != null) details.context.toString(),
    ];
    unawaited(
      crashLogService.recordError(
        details.exception,
        details.stack,
        source: 'flutter',
        context: contextParts.isEmpty ? null : contextParts.join(' | '),
      ),
    );
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    unawaited(crashLogService.recordError(error, stack, source: 'platform'));
    // Log locally without suppressing default fatal crash handling/reporting.
    return false;
  };

  Logger.root.level = kDebugMode ? Level.ALL : Level.OFF;
  if (kDebugMode) {
    Logger.root.onRecord.listen((record) {
      debugPrint(
        '${record.level.name}: ${record.time}: ${record.loggerName}: ${record.message}',
      );
    });
  }

  await Future.wait<void>([
    _initializeDatabase(),
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  ]);

  final localNotificationsService = LocalNotificationsService.create();
  runApp(MyApp(localNotificationsService: localNotificationsService));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeLocalNotifications(localNotificationsService));
  });
}
