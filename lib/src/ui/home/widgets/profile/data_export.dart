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
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/states/backup_state.dart';
import 'backup_passkey_modal.dart';
import 'export_data_modal.dart';

class DataExport extends StatelessWidget {
  final bool isLoading;

  const DataExport({super.key, required this.isLoading});

  Future<void> _onExportDataPressed(BuildContext context) async {
    final format = await showAppModal<ExportDataFormat>(
      context: context,
      builder: (_) => const ExportDataModal(),
    );
    if (!context.mounted || format == null) {
      return;
    }

    switch (format) {
      case ExportDataFormat.encrypted:
        final password = await showAppModal<String>(
          context: context,
          builder: (_) => const BackupPasskeyModal(),
        );
        if (!context.mounted || password == null || password.isEmpty) {
          return;
        }
        await context.read<BackupCubit>().exportEncryptedBackup(password);
      case ExportDataFormat.compressed:
        await context.read<BackupCubit>().exportCompressedBackup();
      case ExportDataFormat.json:
        await context.read<BackupCubit>().exportDataToJson();
    }
  }

  String? _exportResultMessage(BackupState state) {
    final error = state.error;
    if (error != null) {
      return error.description;
    }

    final isSnapshot =
        state.lastCompletedExportKind == BackupExportKind.snapshot;
    if (state.exportCancelled) {
      return isSnapshot
          ? 'Database snapshot export cancelled'
          : 'Data export cancelled';
    }

    if (isSnapshot) {
      final lastSnapshotExport = state.lastSnapshotExport;
      return lastSnapshotExport != null
          ? 'Database snapshot exported to ${lastSnapshotExport.fileName}'
          : null;
    }

    final lastExport = state.lastExport;
    return lastExport != null
        ? 'Data exported to ${lastExport.fileName}'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<BackupCubit, BackupState>(
      buildWhen: (previous, current) =>
          previous.isBusy != current.isBusy ||
          previous.isExporting != current.isExporting,
      listenWhen: (previous, current) =>
          previous.isExporting && !current.isExporting,
      listener: (context, state) {
        final message = _exportResultMessage(state);
        if (message == null) return;
        if (state.error != null) {
          AppSnackBar.showError(context, message);
        } else if (state.exportCancelled) {
          AppSnackBar.showInfo(context, message);
        } else {
          AppSnackBar.showSuccess(context, message);
        }
      },
      builder: (context, state) {
        final isBusy = isLoading || state.isBusy;

        return Column(
          key: const ValueKey('profile-data-export'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Icon(
                  Icons.file_download_outlined,
                  size: sizes.subtitleIconSize,
                ),
                Flexible(
                  child: Text(
                    " Data Export",
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.halfSpacing),
            Row(
              children: [
                Expanded(
                  child: AppTextButton(
                    key: const ValueKey('data-export-json'),
                    onPressed: isBusy
                        ? null
                        : () => _onExportDataPressed(context),
                    isLoading: isBusy,
                    isDense: true,
                    uppercase: false,
                    icon: Icons.description_outlined,
                    label: "Export data",
                  ),
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: AppTextButton(
                    key: const ValueKey('data-export-snapshot'),
                    onPressed: isBusy
                        ? null
                        : () => context
                              .read<BackupCubit>()
                              .exportDatabaseSnapshot(),
                    isLoading: isBusy,
                    isDense: true,
                    uppercase: false,
                    icon: Icons.archive_outlined,
                    label: "Database snapshot",
                  ),
                ),
              ],
            ),
            if (state.isExporting) ...[
              SizedBox(height: sizes.halfSpacing),
              const AppLinearProgressBar(
                key: ValueKey('data-export-progress'),
                value: null,
              ),
            ],
          ],
        );
      },
    );
  }
}
