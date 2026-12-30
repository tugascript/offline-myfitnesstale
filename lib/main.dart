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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import './my_app.dart';
import './src/data/services/diagnostics/local_crash_log_service.dart';
import './src/data/services/notifications/local_notifications_service.dart';
import './src/data/services/sqlite/database_helper.dart';
import './src/utils/log_formatting.dart';

export './src/data/services/backup/backup_background_entrypoint.dart'
    show runScheduledBackupEntrypoint;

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

void _registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    final [
      gplText,
      exceptionText,
      thirdPartyText,
      majorMonoOfl,
      robotoMonoOfl,
    ] = await Future.wait([
      rootBundle.loadString('LICENSE', cache: false),
      rootBundle.loadString('APPLE_APP_STORE_EXCEPTION.md', cache: false),
      rootBundle.loadString('THIRD_PARTY_LICENSES.md', cache: false),
      rootBundle.loadString(
        'assets/fonts/OFL-MajorMonoDisplay.txt',
        cache: false,
      ),
      rootBundle.loadString('assets/fonts/OFL-RobotoMono.txt', cache: false),
    ]);
    yield LicenseEntryWithLineBreaks(const [
      'myfitnesstale',
    ], '$gplText\n\n---\n\n$exceptionText');
    yield LicenseEntryWithLineBreaks(const [
      'myfitnesstale_assets',
    ], thirdPartyText);
    yield LicenseEntryWithLineBreaks(const [
      'Major Mono Display',
    ], majorMonoOfl);
    yield LicenseEntryWithLineBreaks(const ['Roboto Mono'], robotoMonoOfl);
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  svg.cache.maximumSize = 256;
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
      debugPrint(formatLogRecord(record));
    });
  }

  await Future.wait<void>([
    DatabaseHelper().initialize(),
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
