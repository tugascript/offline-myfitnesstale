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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../routing/routes.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/profile_cubit.dart';
import '../../view_models/states/backup_state.dart';
import '../../view_models/states/profile_state.dart';
import '../../widgets/profile/cloud_backup_picker_modal.dart';
import '../../widgets/profile/import_data_modal.dart';
import '../../widgets/profile/import_password_modal.dart';
import '../../widgets/profile/onboarding_form.dart';
import '../../widgets/profile/onboarding_intro.dart';

class OnboardingScreen extends StatelessWidget {
  static const name = "onboarding";

  const OnboardingScreen({super.key});

  Future<void> _onImportPressed(BuildContext context) async {
    final source = await showAppModal<ImportDataSource>(
      context: context,
      builder: (_) => const ImportDataModal(),
    );
    if (!context.mounted || source == null) {
      return;
    }

    switch (source) {
      case ImportDataSource.localJsonFile:
        await context.read<BackupCubit>().importBackupFromFile();
      case ImportDataSource.cloudDrive:
        final isIos = defaultTargetPlatform == TargetPlatform.iOS;
        final provider = BackupProvider.defaultForIos(isIos);
        final backupCubit = context.read<BackupCubit>();
        backupCubit.loadCloudBackupsForRestore(provider);
        final selected = await showAppModal<RemoteBackupFileDto>(
          context: context,
          builder: (_) => CloudBackupPickerModal(provider: provider),
        );
        if (!context.mounted || selected == null) {
          return;
        }
        await backupCubit.restoreFromCloudBackup(
          provider: provider,
          file: selected,
        );
    }
  }

  Future<void> _promptImportPassword(
    BuildContext context,
    String fileName,
    String? errorMessage,
  ) async {
    final cubit = context.read<BackupCubit>();
    final password = await showAppModal<String>(
      context: context,
      builder: (_) =>
          ImportPasswordModal(fileName: fileName, errorMessage: errorMessage),
    );
    if (!context.mounted) {
      unawaited(cubit.cancelPendingImport());
      return;
    }
    if (password == null || password.isEmpty) {
      await cubit.cancelPendingImport();
      return;
    }
    await cubit.submitImportPassword(password);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    // design-system-allow: custom onboarding shell
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(sizes.padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: sizes.spacing),
              const OnboardingIntro(
                title: "Welcome",
                subtitle: "Set up your profile to start on your fitness tale",
              ),
              SizedBox(height: sizes.spacing * 4),
              MultiBlocListener(
                listeners: [
                  BlocListener<ProfileCubit, ProfileState>(
                    listenWhen: (previous, current) {
                      final startedOnboarding =
                          !previous.isLoading &&
                          current.isLoading &&
                          current.profile == null;
                      final completedOnboarding =
                          previous.profile == null &&
                          current.profile != null &&
                          !current.isLoading;
                      return startedOnboarding || completedOnboarding;
                    },
                    listener: (context, state) {
                      final latest = context.read<ProfileCubit>().state;
                      if (latest.isLoading ||
                          (latest.profile != null &&
                              !latest.isLoading &&
                              latest.isInitiated)) {
                        GoRouter.maybeOf(context)?.go(Routes.home.name);
                      }
                    },
                  ),
                  BlocListener<BackupCubit, BackupState>(
                    listenWhen: (previous, current) =>
                        (previous.isImporting && !current.isImporting) ||
                        (!previous.importCancelled && current.importCancelled),
                    listener: (context, state) {
                      final pending = state.pendingEncryptedImport;
                      if (pending != null) {
                        _promptImportPassword(
                          context,
                          pending.originalFileName,
                          state.error?.description,
                        );
                        return;
                      }

                      final error = state.error;
                      if (error != null) {
                        AppSnackBar.showError(context, error.description);
                        return;
                      }

                      if (state.importCancelled) {
                        AppSnackBar.showInfo(context, 'Data import cancelled');
                        return;
                      }

                      if (state.lastImport != null) {
                        context.read<ProfileCubit>().loadInitialData();
                      }
                    },
                  ),
                ],
                child: BlocBuilder<BackupCubit, BackupState>(
                  buildWhen: (previous, current) =>
                      previous.isBusy != current.isBusy,
                  builder: (context, backupState) {
                    return BlocBuilder<ProfileCubit, ProfileState>(
                      buildWhen: (previous, current) =>
                          previous.onboardingDraft != current.onboardingDraft ||
                          previous.isLoading != current.isLoading ||
                          previous.error != current.error,
                      builder: (context, state) {
                        final draft = state.onboardingDraft;
                        final isBusy = state.isLoading || backupState.isBusy;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (state.error != null) ...[
                              AppCallout(
                                key: const ValueKey('onboarding-error'),
                                tone: AppCalloutTone.danger,
                                icon: Icons.error_outline,
                                message: state.error!.description,
                              ),
                              SizedBox(height: sizes.spacing),
                            ],
                            AppOutlinedButton(
                              key: const ValueKey('onboarding-import-data'),
                              isLoading: isBusy,
                              label: 'Import data',
                              icon: Icons.file_upload_outlined,
                              onPressed: () => _onImportPressed(context),
                            ),
                            SizedBox(height: sizes.doubleSpacing),
                            OnboardingForm(
                              initialUnits: draft?.units ?? Units.metric,
                              initialThemeMode:
                                  draft?.theme ?? ThemeType.system,
                              initialName: draft?.name ?? "",
                              initialHeight: draft?.height ?? 176,
                              // average height for a male in cm
                              initialGender: draft?.gender ?? Gender.male,
                              initialBirthday:
                                  draft?.birthday ??
                                  DateTime.now().subtract(
                                    Duration(days: (365.25 * 25).floor()),
                                  ),
                              submitButtonLabel: "Create & get started",
                              isLoading: isBusy,
                              onSubmit:
                                  ({
                                    required Units units,
                                    required ThemeType theme,
                                    required String name,
                                    required int height,
                                    required Gender gender,
                                    required DateTime birthday,
                                    required Set<SeedPack> seedPacks,
                                    required bool notificationsOn,
                                  }) {
                                    context.read<ProfileCubit>().onboardProfile(
                                      units: units,
                                      theme: theme,
                                      name: name,
                                      height: height,
                                      gender: gender,
                                      birthday: birthday,
                                      seedPacks: seedPacks,
                                      notificationsOn: notificationsOn,
                                    );
                                  },
                              initialSeedPacks:
                                  draft?.seedPacks ?? SeedPack.all,
                              initialNotificationsOn:
                                  draft?.notificationsOn ?? false,
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
