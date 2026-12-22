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
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/backup_config_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/backup_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/db_snapshot_export_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/json_export_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/inputs/backup_config_input.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/reminders_config_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/crash_logs_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/backup_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/backup_passkey_modal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/backup_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/data_export.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/export_data_modal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/reminders_settings_config.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/settings_config.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/backup_test_fakes.dart';
import '../../support/test_database.dart';

class _TestProfileCubit extends ProfileCubit {
  _TestProfileCubit() : super(profileRepository: ProfileRepository.create()) {
    emit(
      ProfileState(
        profile: ProfileDto(
          id: 1,
          name: 'Tester',
          height: 175,
          gender: Gender.other,
          birthdate: DateTime(1990),
        ),
        system: const SystemDto(
          id: 1,
          units: Units.metric,
          theme: ThemeType.system,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
        ),
        remindersConfig: RemindersConfigDto(
          id: 1,
          workoutsOn: false,
          workoutsReminderTime: const TimeOfDayValue(hour: 8, minute: 0),
          weightRecordsOn: false,
          weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
          macroTrackingOn: false,
          macroTrackingReminderTime: const TimeOfDayValue(hour: 8, minute: 0),
        ),
        isLoading: false,
        isInitiated: true,
      ),
    );
  }
}

class _TestBackupCubit extends BackupCubit {
  final Completer<void>? gate;
  final ErrorState? errorResult;
  final bool cancelResult;
  int exportCalls = 0;
  int encryptedExportCalls = 0;
  int compressedExportCalls = 0;
  String? lastEncryptedPassword;
  int snapshotExportCalls = 0;
  int runBackupNowCalls = 0;
  int reconnectCalls = 0;

  _TestBackupCubit({
    this.gate,
    this.errorResult,
    this.cancelResult = false,
    BackupConfigDto? initialConfig,
  }) : super(backupRepository: BackupRepository.create()) {
    if (initialConfig != null) {
      emit(state.copyWith(config: Nullable(initialConfig)));
    }
  }

  @override
  Future<void> loadBackupConfig() async {
    if (state.config != null) return;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    emit(
      state.copyWith(
        isLoadingConfig: false,
        config: Nullable(BackupConfigDto.initial(isIos: isIos)),
      ),
    );
  }

  @override
  Future<void> toggleBackupsOn(bool enabled) async {
    final current =
        state.config ??
        BackupConfigDto.initial(
          isIos: defaultTargetPlatform == TargetPlatform.iOS,
        );
    emit(
      state.copyWith(
        config: Nullable(
          current.copyWith(
            backupsOn: enabled,
            encrypted: enabled ? current.encrypted : false,
          ),
        ),
      ),
    );
  }

  @override
  Future<void> updateBackupSchedule(BackupSchedule schedule) async {
    final current = state.config;
    if (current == null) return;
    emit(
      state.copyWith(config: Nullable(current.copyWith(schedule: schedule))),
    );
  }

  @override
  Future<void> updateBackupProvider(BackupProvider provider) async {
    final current = state.config;
    if (current == null) return;
    emit(
      state.copyWith(config: Nullable(current.copyWith(provider: provider))),
    );
  }

  @override
  Future<void> toggleBackupEncryption({
    required bool encrypted,
    String? passkey,
  }) async {
    final current = state.config;
    if (current == null) return;
    emit(
      state.copyWith(
        config: Nullable(
          current.copyWith(
            encrypted: encrypted,
            hasStoredPasskey: encrypted,
            lastError: encrypted ? const Nullable(null) : null,
            lastErrorCode: encrypted ? const Nullable(null) : null,
          ),
        ),
      ),
    );
  }

  @override
  Future<void> toggleWifiOnly(bool wifiOnly) async {
    final current = state.config;
    if (current == null) return;
    emit(
      state.copyWith(config: Nullable(current.copyWith(wifiOnly: wifiOnly))),
    );
  }

  @override
  Future<void> reconnectBackupProvider() async {
    reconnectCalls++;
    final current = state.config;
    if (current == null) return;
    emit(
      state.copyWith(
        config: Nullable(
          current.copyWith(
            lastError: const Nullable(null),
            lastErrorCode: const Nullable(null),
          ),
        ),
      ),
    );
  }

  @override
  Future<void> runBackupNow() async {
    runBackupNowCalls++;
    final current = state.config;
    if (current == null) return;
    final record = BackupRecordDto(
      id: 1,
      provider: current.provider,
      status: BackupRunStatus.completed,
      startedAt: DateTime.utc(2026, 12, 16, 10, 0),
      finishedAt: DateTime.utc(2026, 12, 16, 10, 1),
      path: 'my_fitness_tale_backup_20261216_100000.umftbackup',
      encrypted: current.encrypted,
      schemaVersion: 1,
      sizeBytes: 1024,
    );
    emit(
      state.copyWith(
        isRunningScheduledBackup: false,
        lastScheduledBackup: Nullable(record),
        config: Nullable(
          current.copyWith(lastCompletedBackup: Nullable(record)),
        ),
      ),
    );
  }

  @override
  Future<void> exportDataToJson() async {
    if (state.isExporting) return;
    exportCalls++;
    emit(
      state.copyWith(
        isExporting: true,
        activeExportKind: const Nullable(BackupExportKind.json),
        error: const Nullable(null),
        exportCancelled: false,
      ),
    );
    if (gate != null) {
      await gate!.future;
    }
    if (isClosed) return;

    if (errorResult != null) {
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.json),
          exportCancelled: false,
          error: Nullable(errorResult),
        ),
      );
      return;
    }

    if (cancelResult) {
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.json),
          lastExport: const Nullable(null),
          exportCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isExporting: false,
        activeExportKind: const Nullable(null),
        lastCompletedExportKind: const Nullable(BackupExportKind.json),
        lastExport: Nullable(
          JsonExportDto(
            fileName: 'my_fitness_tale_export_test.json',
            filePath: '/tmp/exports/my_fitness_tale_export_test.json',
            migrationVersion: 1,
            exportedAt: DateTime.utc(2026, 12, 4),
            totalRows: 12,
            tableCounts: const {'profiles': 1},
          ),
        ),
        exportCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<void> exportCompressedBackup() async {
    compressedExportCalls++;
    await exportDataToJson();
  }

  @override
  Future<void> exportEncryptedBackup(String password) async {
    encryptedExportCalls++;
    lastEncryptedPassword = password;
    await exportDataToJson();
  }

  @override
  Future<void> exportDatabaseSnapshot() async {
    if (state.isExporting) return;
    snapshotExportCalls++;
    emit(
      state.copyWith(
        isExporting: true,
        activeExportKind: const Nullable(BackupExportKind.snapshot),
        error: const Nullable(null),
        exportCancelled: false,
      ),
    );
    if (gate != null) {
      await gate!.future;
    }
    if (isClosed) return;

    if (errorResult != null) {
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
          exportCancelled: false,
          error: Nullable(errorResult),
        ),
      );
      return;
    }

    if (cancelResult) {
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
          lastSnapshotExport: const Nullable(null),
          exportCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isExporting: false,
        activeExportKind: const Nullable(null),
        lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
        lastSnapshotExport: Nullable(
          DbSnapshotExportDto(
            fileName: 'my_fitness_tale_snapshot_test.db',
            filePath: '/tmp/exports/my_fitness_tale_snapshot_test.db',
            migrationVersion: 1,
            exportedAt: DateTime.utc(2026, 12, 5),
            sizeBytes: 4096,
          ),
        ),
        exportCancelled: false,
        error: const Nullable(null),
      ),
    );
  }
}

void main() {
  Widget buildSubject(
    _TestProfileCubit cubit, {
    BackupCubit? backupCubit,
    AppScreenSize screenSize = AppScreenSize.md,
    TextScaler? textScaler,
  }) {
    final sizes = AppSizes.forScreenSize(screenSize);
    final resolvedBackupCubit = backupCubit ?? _TestBackupCubit();
    if (backupCubit == null) {
      addTearDown(resolvedBackupCubit.close);
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileCubit>.value(value: cubit),
        BlocProvider<BackupCubit>.value(value: resolvedBackupCubit),
        BlocProvider<CrashLogsCubit>(create: (_) => CrashLogsCubit()),
      ],
      child: MaterialApp(
        builder: textScaler == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: child!,
              ),
        home: AppSizesScope(
          sizes: sizes,
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(sizes.viewPadding),
                child: BlocBuilder<ProfileCubit, ProfileState>(
                  builder: (context, state) {
                    return SettingsConfig(
                      profileId: state.profile!.id,
                      system: state.system!,
                      remindersConfig: state.remindersConfig!,
                      isLoading: state.isLoading,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'renders BackupSettingsConfig and DataExport as separate sections after Reminders',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final cubit = _TestProfileCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(buildSubject(cubit));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('profile-backup-settings')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('profile-data-export')), findsOneWidget);
      expect(find.text(' Backups'), findsOneWidget);
      expect(find.text('(Coming Soon)'), findsNothing);
      expect(find.text(' Data Export'), findsOneWidget);

      expect(find.text('Backups'), findsOneWidget);
      expect(find.text('Provider'), findsOneWidget);
      expect(find.text('Schedule'), findsNothing);
      expect(find.text('Encrypted'), findsNothing);
      expect(find.byKey(const ValueKey('backup-backups-on')), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-schedule')), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-provider')), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-encrypted')), findsOneWidget);
      expect(find.byIcon(Icons.lock_open), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('Google Drive'), findsOneWidget);

      final backupsSwitchRect = tester.getRect(
        find.byKey(const ValueKey('backup-backups-on')),
      );
      final scheduleRect = tester.getRect(
        find.byKey(const ValueKey('backup-schedule')),
      );
      expect(scheduleRect.left, greaterThan(backupsSwitchRect.right));
      expect(
        (scheduleRect.center.dy - backupsSwitchRect.center.dy).abs(),
        lessThan(10),
      );

      final providerRect = tester.getRect(
        find.byKey(const ValueKey('backup-provider')),
      );
      final encryptedSwitchRect = tester.getRect(
        find.byKey(const ValueKey('backup-encrypted')),
      );
      expect(encryptedSwitchRect.left, greaterThan(providerRect.right));
      expect(
        (encryptedSwitchRect.center.dy - providerRect.center.dy).abs(),
        lessThan(10),
      );

      expect(find.byKey(const ValueKey('data-export-json')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('data-export-snapshot')),
        findsOneWidget,
      );
      expect(find.text('Export data'), findsOneWidget);
      expect(find.text('Database snapshot'), findsOneWidget);

      final remindersTop = tester
          .getTopLeft(find.byType(RemindersSettingsConfig))
          .dy;
      final backupTop = tester.getTopLeft(find.byType(BackupSettingsConfig)).dy;
      final exportTop = tester.getTopLeft(find.byType(DataExport)).dy;
      expect(backupTop, greaterThan(remindersTop));
      expect(exportTop, greaterThan(backupTop));

      final jsonRect = tester.getRect(
        find.byKey(const ValueKey('data-export-json')),
      );
      final snapshotRect = tester.getRect(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      expect(jsonRect.top, equals(snapshotRect.top));
      expect(snapshotRect.left, greaterThan(jsonRect.left));
    },
  );

  testWidgets(
    'defaults provider to iCloud on iOS and Google Drive on Android',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final cubit = _TestProfileCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(buildSubject(cubit));
      await tester.pumpAndSettle();

      expect(find.text('iCloud'), findsOneWidget);
    },
  );

  testWidgets(
    'disables schedule and encrypted while keeping provider and export buttons clickable when backups are off',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit();
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('backup-schedule')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Weekly'), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey('backup-provider')));
      await tester.tap(
        find.byKey(const ValueKey('backup-provider')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Local File'), findsOneWidget);
      await tester.tap(find.text('Google Drive').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-encrypted')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-encrypted')));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsNothing);

      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-snapshot')));
      await tester.pumpAndSettle();
      expect(backupCubit.snapshotExportCalls, 1);
      expect(
        find.text(
          'Database snapshot exported to my_fitness_tale_snapshot_test.db',
        ),
        findsOneWidget,
      );

      ScaffoldMessenger.of(tester.element(find.byType(DataExport)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('data-export-json')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-data-plain-json')));
      await tester.pumpAndSettle();
      expect(backupCubit.exportCalls, 1);
      expect(
        find.text('Data exported to my_fitness_tale_export_test.json'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'enables scheduled backups, configures encryption and wifi-only, triggers Back up now, and handles reconnect callout',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit();
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      final backupsSwitch = tester.widget<AppSwitch>(
        find.byKey(const ValueKey('backup-backups-on')),
      );
      expect(backupsSwitch.enabled, isTrue);
      expect(backupsSwitch.value, isFalse);

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-backups-on')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-backups-on')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<AppSwitch>(find.byKey(const ValueKey('backup-backups-on')))
            .value,
        isTrue,
      );
      expect(find.byKey(const ValueKey('backup-wifi-only')), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-now-button')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-encrypted')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-encrypted')));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'my-backup-passkey',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'my-backup-passkey',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(backupCubit.state.config?.encrypted, isTrue);
      expect(
        find.byKey(const ValueKey('backup-change-passkey')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-wifi-only')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-wifi-only')));
      await tester.pumpAndSettle();
      expect(backupCubit.state.config?.wifiOnly, isFalse);

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-now-button')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-now-button')));
      await tester.pumpAndSettle();
      expect(backupCubit.runBackupNowCalls, 1);

      // Error callout + Reconnect action
      final errorCubit = _TestBackupCubit(
        initialConfig: const BackupConfigDto(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          lastError: 'Google Drive authorization expired.',
          lastErrorCode: BackupErrorCode.authRequired,
        ),
      );
      addTearDown(errorCubit.close);
      await tester.pumpWidget(buildSubject(cubit, backupCubit: errorCubit));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('backup-error-callout')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-error-action')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-error-action')));
      await tester.pumpAndSettle();
      expect(errorCubit.reconnectCalls, 1);
      expect(find.byKey(const ValueKey('backup-error-callout')), findsNothing);
    },
  );

  testWidgets(
    'BackupPasskeyModal validates input and returns submitted passkey',
    (tester) async {
      String? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<String>(
                    context: context,
                    builder: (_) => const BackupPasskeyModal(),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      // Open modal and cancel -> returns null
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsNothing);
      expect(result, isNull);

      // Re-open modal and test visibility tooltips, validation, and saving
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      expect(find.byTooltip('Show passkey'), findsOneWidget);
      expect(find.byTooltip('Show confirm passkey'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('backup-passkey-visibility')));
      await tester.tap(
        find.byKey(const ValueKey('backup-passkey-confirm-visibility')),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hide passkey'), findsOneWidget);
      expect(find.byTooltip('Hide confirm passkey'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'short',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'mismatch',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(
        find.text('Passkey must be at least 8 characters'),
        findsOneWidget,
      );
      expect(find.text('Passkeys do not match'), findsOneWidget);
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      final oversizedPasskey = '€' * 86;
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        oversizedPasskey,
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        oversizedPasskey,
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(find.text('Passkey must be at most 256 bytes'), findsOneWidget);
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'my-secure-passkey',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'my-secure-passkey',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();

      expect(find.byType(BackupPasskeyModal), findsNothing);
      expect(result, equals('my-secure-passkey'));
    },
  );

  testWidgets('renders without overflow on narrow xs screen', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final cubit = _TestProfileCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(buildSubject(cubit, screenSize: AppScreenSize.xs));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(BackupSettingsConfig), findsOneWidget);
    expect(find.byType(DataExport), findsOneWidget);
  });

  testWidgets(
    'disables export buttons while exporting and shows error snackbar on failure',
    (tester) async {
      final cubit = _TestProfileCubit();
      final gate = Completer<void>();
      final backupCubit = _TestBackupCubit(
        gate: gate,
        errorResult: const ErrorState(
          type: 'Operation Failure',
          description: 'Failed to export data to JSON',
        ),
      );
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-json')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-json')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-data-plain-json')));
      await tester.pump();
      await tester.pump();

      expect(backupCubit.state.isExporting, isTrue);
      expect(
        find.byKey(const ValueKey('data-export-progress')),
        findsOneWidget,
      );
      final jsonButton = tester.widget<AppTextButton>(
        find.byKey(const ValueKey('data-export-json')),
      );
      final snapshotButton = tester.widget<AppTextButton>(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      expect(jsonButton.onPressed, isNull);
      expect(snapshotButton.onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();

      expect(backupCubit.state.isExporting, isFalse);
      expect(find.byKey(const ValueKey('data-export-progress')), findsNothing);
      expect(find.text('Failed to export data to JSON'), findsOneWidget);
    },
  );

  testWidgets(
    'DataExport renders without overflow at 200% text scaling on narrow screen',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backupCubit = _TestBackupCubit();
      addTearDown(backupCubit.close);

      await tester.pumpWidget(
        BlocProvider<BackupCubit>.value(
          value: backupCubit,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: AppSizesScope(
              sizes: AppSizes.xs,
              child: Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(AppSizes.xs.viewPadding),
                  child: const DataExport(isLoading: false),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DataExport), findsOneWidget);
    },
  );

  testWidgets(
    'shows cancellation snackbar when user cancels saving exported JSON',
    (tester) async {
      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit(cancelResult: true);
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-json')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-json')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-data-plain-json')));
      await tester.pumpAndSettle();

      expect(find.text('Data export cancelled'), findsOneWidget);
      expect(find.textContaining('Data exported to'), findsNothing);
    },
  );

  testWidgets(
    'ExportDataModal supports encrypted (.emftbackup) and compressed (.umftbackup) export flows',
    (tester) async {
      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit();
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      // Compressed (.umftbackup)
      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-json')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-json')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-data-compressed')));
      await tester.pumpAndSettle();
      expect(backupCubit.compressedExportCalls, 1);

      // Encrypted (.emftbackup) -> prompts BackupPasskeyModal
      ScaffoldMessenger.of(tester.element(find.byType(DataExport)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-json')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-json')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-data-encrypted')));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'strong-backup-pass',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'strong-backup-pass',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();

      expect(backupCubit.encryptedExportCalls, 1);
      expect(backupCubit.lastEncryptedPassword, 'strong-backup-pass');
    },
  );

  testWidgets(
    'ExportDataModal renders without overflow on 320px screen at 200% text scaling',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: const AppSizesScope(
            sizes: AppSizes.xs,
            child: Scaffold(body: Center(child: ExportDataModal())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ExportDataModal), findsOneWidget);
      expect(
        find.byKey(const ValueKey('export-data-encrypted')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('export-data-compressed')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('export-data-plain-json')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'disables export buttons while exporting database snapshot and shows error snackbar on failure',
    (tester) async {
      final cubit = _TestProfileCubit();
      final gate = Completer<void>();
      final backupCubit = _TestBackupCubit(
        gate: gate,
        errorResult: const ErrorState(
          type: 'Operation Failure',
          description: 'Failed to export database snapshot',
        ),
      );
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-snapshot')));
      await tester.pump();

      expect(backupCubit.state.isExportingSnapshot, isTrue);
      expect(
        find.byKey(const ValueKey('data-export-progress')),
        findsOneWidget,
      );
      final jsonButton = tester.widget<AppTextButton>(
        find.byKey(const ValueKey('data-export-json')),
      );
      final snapshotButton = tester.widget<AppTextButton>(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      expect(jsonButton.onPressed, isNull);
      expect(snapshotButton.onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();

      expect(backupCubit.state.isExporting, isFalse);
      expect(find.byKey(const ValueKey('data-export-progress')), findsNothing);
      expect(find.text('Failed to export database snapshot'), findsOneWidget);
    },
  );

  testWidgets(
    'shows cancellation snackbar when user cancels saving database snapshot',
    (tester) async {
      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit(cancelResult: true);
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      await tester.tap(find.byKey(const ValueKey('data-export-snapshot')));
      await tester.pumpAndSettle();

      expect(find.text('Database snapshot export cancelled'), findsOneWidget);
      expect(
        find.textContaining('Database snapshot exported to'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'BackupSettingsConfig renders without overflow at 320px width and 200% text scaling',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit(
        initialConfig: BackupConfigDto(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          hasStoredPasskey: true,
          wifiOnly: true,
          destinationLabel: 'My Fitness Tale Backups',
          lastError: 'Backup passkey is missing for scheduled backups.',
          lastErrorCode: BackupErrorCode.passkeyMissing,
        ),
      );
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(
        BlocProvider<BackupCubit>.value(
          value: backupCubit,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: AppSizesScope(
              sizes: AppSizes.forScreenSize(AppScreenSize.sm),
              child: const Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: BackupSettingsConfig(isLoading: false),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('backup-error-callout')),
        findsOneWidget,
      );
      expect(find.text('Set passkey'), findsOneWidget);
    },
  );

  testWidgets(
    'BackupErrorCode.passkeyMissing Set passkey action opens modal and re-enables encryption',
    (tester) async {
      final cubit = _TestProfileCubit();
      final backupCubit = _TestBackupCubit(
        initialConfig: BackupConfigDto(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          hasStoredPasskey: false,
          wifiOnly: true,
          lastError: 'Scheduled backup passkey is missing.',
          lastErrorCode: BackupErrorCode.passkeyMissing,
        ),
      );
      addTearDown(cubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('backup-error-action')),
      );
      await tester.tap(find.byKey(const ValueKey('backup-error-action')));
      await tester.pumpAndSettle();

      expect(find.byType(BackupPasskeyModal), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'recovered-passkey',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'recovered-passkey',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AppSaveButtons),
          matching: find.byType(AppElevatedButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(backupCubit.state.config?.encrypted, isTrue);
      expect(backupCubit.state.config?.hasStoredPasskey, isTrue);
      expect(backupCubit.state.config?.lastError, isNull);
    },
  );

  testWidgets(
    'provider dropdown resets to persisted provider when connect() is cancelled',
    (tester) async {
      final testDb = TestDatabase();
      Directory? tempDir;
      late BackupRepository repo;
      final localDestination = FakeBackupDestination(BackupProvider.localFile)
        ..connectResult = const BackupDestinationSetupResult(cancelled: true);

      try {
        await tester.runAsync(() async {
          await testDb.initialize();
          tempDir = await Directory.systemTemp.createTemp(
            'backup_dropdown_cancel_test_',
          );
          final db = await testDb.db;
          const now = 1764840000;
          await db.insert(
            Profile.table,
            const Profile(
              id: 1,
              name: 'Dropdown User',
              height: 175,
              gender: Gender.other,
              birthdate: 19950101,
              createdAt: now,
              updatedAt: now,
            ).toMap(),
          );
          await db.insert(
            System.table,
            const System(
              id: 1,
              theme: ThemeType.light,
              units: Units.metric,
              initialSetup: SetUpStatus.completed,
              notificationsOn: false,
              profileId: 1,
              createdAt: now,
              updatedAt: now,
            ).toMap(),
          );

          repo = BackupRepository.create(
            databaseHelper: DatabaseHelper(),
            fileStorageService: LocalFileStorageService.create(
              directoryProvider: () async => tempDir!,
            ),
            secureStorageService: SecureStorageService(
              storage: InMemoryFlutterSecureStorage(),
            ),
            schedulerService: BackupSchedulerService(
              client: FakeBackupSchedulerClient(),
            ),
            connectivityService: NetworkConnectivityService(
              client: FakeNetworkConnectivityClient(),
            ),
            destinations: {
              BackupProvider.googleDrive: FakeBackupDestination(
                BackupProvider.googleDrive,
              ),
              BackupProvider.localFile: localDestination,
            },
            nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
            isIos: false,
          );
          await repo.saveBackupConfig(
            const BackupConfigInput(
              provider: BackupProvider.googleDrive,
              schedule: BackupSchedule.daily,
              backupsOn: true,
              encrypted: false,
            ),
          );
        });

        final cubit = _TestProfileCubit();
        final backupCubit = BackupCubit(backupRepository: repo);
        addTearDown(cubit.close);
        addTearDown(backupCubit.close);

        await tester.runAsync(() => backupCubit.loadBackupConfig());
        await tester.pumpWidget(buildSubject(cubit, backupCubit: backupCubit));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('backup-provider')),
            matching: find.text(BackupProvider.googleDrive.displayName),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey('backup-provider')),
        );
        await tester.tap(find.byKey(const ValueKey('backup-provider')));
        await tester.pumpAndSettle();

        await tester.tap(find.text(BackupProvider.localFile.displayName).last);
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        expect(backupCubit.state.config?.provider, BackupProvider.googleDrive);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('backup-provider')),
            matching: find.text(BackupProvider.googleDrive.displayName),
          ),
          findsOneWidget,
        );
      } finally {
        await tester.runAsync(() async {
          await testDb.destroy();
          if (tempDir != null && tempDir!.existsSync()) {
            await tempDir!.delete(recursive: true);
          }
        });
      }
    },
  );
}
