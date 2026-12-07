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
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/db_snapshot_export_dto.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/json_export_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/reminders_config_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/sharp_switch.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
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

  _TestBackupCubit({this.gate, this.errorResult, this.cancelResult = false})
    : super(backupRepository: BackupRepository.create());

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
    ScreenSize screenSize = ScreenSize.md,
    TextScaler? textScaler,
  }) {
    final sizes = DataDisplaySizes.getDataDisplaySizes(screenSize);
    final resolvedBackupCubit = backupCubit ?? _TestBackupCubit();
    if (backupCubit == null) {
      addTearDown(resolvedBackupCubit.close);
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileCubit>.value(value: cubit),
        BlocProvider<BackupCubit>.value(value: resolvedBackupCubit),
      ],
      child: MaterialApp(
        builder: textScaler == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: child!,
              ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(sizes.viewPadding),
              child: BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) {
                  return SettingsConfig(
                    profileId: state.profile!.id,
                    sizes: sizes,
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
      expect(find.text('(Coming Soon)'), findsOneWidget);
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
    'disables schedule, provider, and encrypted when backups are off while export buttons remain clickable',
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

      await tester.tap(
        find.byKey(const ValueKey('backup-provider')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Local File'), findsNothing);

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
    'keeps backup controls disabled when tapped until backups are implemented',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final cubit = _TestProfileCubit();
      addTearDown(cubit.close);

      await tester.pumpWidget(buildSubject(cubit));
      await tester.pumpAndSettle();

      final backupsSwitch = tester.widget<SharpSwitch>(
        find.byKey(const ValueKey('backup-backups-on')),
      );
      expect(backupsSwitch.enabled, isFalse);
      expect(backupsSwitch.value, isFalse);

      await tester.tap(find.byKey(const ValueKey('backup-backups-on')));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<SharpSwitch>(
              find.byKey(const ValueKey('backup-backups-on')),
            )
            .value,
        isFalse,
      );

      await tester.tap(
        find.byKey(const ValueKey('backup-schedule')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Weekly'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('backup-provider')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Local File'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('backup-encrypted')));
      await tester.pumpAndSettle();
      expect(find.byType(BackupPasskeyModal), findsNothing);
    },
  );

  testWidgets(
    'BackupPasskeyModal validates input and returns submitted passkey',
    (tester) async {
      final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.md);
      String? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showDialog<String>(
                    context: context,
                    builder: (_) => BackupPasskeyModal(sizes: sizes),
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

    await tester.pumpWidget(buildSubject(cubit, screenSize: ScreenSize.xs));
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
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final jsonButton = tester.widget<ButtonStyleButton>(
        find.byKey(const ValueKey('data-export-json')),
      );
      final snapshotButton = tester.widget<ButtonStyleButton>(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      expect(jsonButton.onPressed, isNull);
      expect(snapshotButton.onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();

      expect(backupCubit.state.isExporting, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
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

      final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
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
            home: Scaffold(
              body: Padding(
                padding: EdgeInsets.all(sizes.viewPadding),
                child: DataExport(sizes: sizes, isLoading: false),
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

      final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(child: ExportDataModal(sizes: sizes)),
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
        find.descendant(
          of: find.byKey(const ValueKey('data-export-snapshot')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('data-export-json')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      final jsonButton = tester.widget<ButtonStyleButton>(
        find.byKey(const ValueKey('data-export-json')),
      );
      final snapshotButton = tester.widget<ButtonStyleButton>(
        find.byKey(const ValueKey('data-export-snapshot')),
      );
      expect(jsonButton.onPressed, isNull);
      expect(snapshotButton.onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();

      expect(backupCubit.state.isExporting, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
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
}
