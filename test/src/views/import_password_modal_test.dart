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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/onboarding_screen.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/import_password_modal.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

final class _StubProfileCubit extends ProfileCubit {
  _StubProfileCubit() : super(profileRepository: ProfileRepository.create()) {
    emit(const ProfileState(isLoading: false, isInitiated: true));
  }
}

final class _EncryptedImportTestBackupCubit extends BackupCubit {
  final List<String> submittedPasswords = <String>[];
  int cancelCalls = 0;

  _EncryptedImportTestBackupCubit()
    : super(backupRepository: BackupRepository.create());

  @override
  Future<void> importBackupFromFile() async {
    emit(
      state.copyWith(
        isImporting: true,
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
    emit(
      state.copyWith(
        isImporting: false,
        pendingEncryptedImport: const Nullable(
          StagedImportDto(
            filePath: '/tmp/staged.emftbackup',
            originalFileName: 'my_backup.emftbackup',
            format: BackupFileFormat.encryptedBackup,
          ),
        ),
      ),
    );
  }

  @override
  Future<void> submitImportPassword(String password) async {
    submittedPasswords.add(password);
    emit(
      state.copyWith(
        isImporting: true,
        error: const Nullable(null),
        importCancelled: false,
      ),
    );
    emit(
      state.copyWith(
        isImporting: false,
        pendingEncryptedImport: Nullable(state.pendingEncryptedImport),
        error: Nullable(
          ErrorState(
            type: BackupImportErrorTypes.incorrectPassword.name,
            description: 'Incorrect backup password or corrupted backup file',
          ),
        ),
      ),
    );
  }

  @override
  Future<void> cancelPendingImport() async {
    cancelCalls++;
    emit(
      state.copyWith(
        isImporting: false,
        pendingEncryptedImport: const Nullable(null),
        importCancelled: true,
        error: const Nullable(null),
      ),
    );
  }
}

void main() {
  testWidgets(
    'ImportPasswordModal validates empty/oversized input, toggles visibility, shows error, and returns password',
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
                    builder: (_) => ImportPasswordModal(
                      sizes: sizes,
                      fileName: 'backup.emftbackup',
                      errorMessage: 'Incorrect backup password',
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-password-modal')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('import-password-error')),
        findsOneWidget,
      );
      expect(find.text('Incorrect backup password'), findsOneWidget);

      // Empty password rejected.
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter the backup password'), findsOneWidget);
      expect(find.byType(ImportPasswordModal), findsOneWidget);

      // Oversized (>256 UTF-8 bytes) rejected.
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        '€' * 86,
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(find.text('Password must be at most 256 bytes'), findsOneWidget);

      // Visibility toggle switches icon and accessible tooltip.
      expect(find.byIcon(Icons.visibility), findsOneWidget);
      expect(find.byTooltip('Show password'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('import-password-visibility')),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);
      expect(find.byTooltip('Hide password'), findsOneWidget);

      // Valid password pops with value.
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        'valid-secret-password',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();

      expect(find.byType(ImportPasswordModal), findsNothing);
      expect(result, 'valid-secret-password');
    },
  );

  testWidgets(
    'ImportPasswordModal renders without overflow on 320px screen at 200% text scaling',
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
            body: Center(
              child: ImportPasswordModal(
                sizes: sizes,
                fileName:
                    'very_long_my_fitness_tale_backup_20261207.emftbackup',
                errorMessage:
                    'Incorrect backup password or corrupted backup file',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(ImportPasswordModal), findsOneWidget);
    },
  );

  testWidgets(
    'OnboardingScreen opens ImportPasswordModal on staged .emftbackup, retries on wrong password, and cancels cleanly',
    (tester) async {
      final profileCubit = _StubProfileCubit();
      final backupCubit = _EncryptedImportTestBackupCubit();
      addTearDown(profileCubit.close);
      addTearDown(backupCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<BackupCubit>.value(value: backupCubit),
          ],
          child: const MaterialApp(home: OnboardingScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Trigger import -> From Files -> stages .emftbackup -> opens ImportPasswordModal.
      await tester.tap(find.byKey(const ValueKey('onboarding-import-data')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-data-from-files')));
      await tester.pumpAndSettle();

      expect(find.byType(ImportPasswordModal), findsOneWidget);
      expect(find.textContaining('my_backup.emftbackup'), findsOneWidget);

      // Submit wrong password -> modal reopens with error message.
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        'wrong-pass',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();

      expect(backupCubit.submittedPasswords, ['wrong-pass']);
      expect(find.byType(ImportPasswordModal), findsOneWidget);
      expect(
        find.text('Incorrect backup password or corrupted backup file'),
        findsOneWidget,
      );

      // Cancel modal -> invokes cancelPendingImport and shows cancellation snackbar.
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      expect(find.byType(ImportPasswordModal), findsNothing);
      expect(backupCubit.cancelCalls, 1);
      expect(find.text('Data import cancelled'), findsOneWidget);
    },
  );
}
