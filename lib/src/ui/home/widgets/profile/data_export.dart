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

import '../../../core/sizes/data_display_sizes.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/states/backup_state.dart';
import 'backup_passkey_modal.dart';
import 'export_data_modal.dart';

class DataExport extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final bool isLoading;

  const DataExport({super.key, required this.sizes, required this.isLoading});

  Future<void> _onExportDataPressed(BuildContext context) async {
    final format = await showDialog<ExportDataFormat>(
      context: context,
      builder: (_) => ExportDataModal(sizes: sizes),
    );
    if (!context.mounted || format == null) {
      return;
    }

    switch (format) {
      case ExportDataFormat.encrypted:
        final password = await showDialog<String>(
          context: context,
          builder: (_) => BackupPasskeyModal(sizes: sizes),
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

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BackupCubit, BackupState>(
      listenWhen: (previous, current) =>
          previous.isExporting && !current.isExporting,
      listener: (context, state) {
        final error = state.error;
        if (error != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(error.description)));
          return;
        }

        final isSnapshot =
            state.lastCompletedExportKind == BackupExportKind.snapshot;

        if (state.exportCancelled) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  isSnapshot
                      ? 'Database snapshot export cancelled'
                      : 'Data export cancelled',
                ),
              ),
            );
          return;
        }

        if (isSnapshot) {
          final lastSnapshotExport = state.lastSnapshotExport;
          if (lastSnapshotExport != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    'Database snapshot exported to ${lastSnapshotExport.fileName}',
                  ),
                ),
              );
          }
          return;
        }

        final lastExport = state.lastExport;
        if (lastExport != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Data exported to ${lastExport.fileName}'),
              ),
            );
        }
      },
      builder: (context, state) {
        final isBusy = isLoading || state.isExporting;

        return Column(
          key: const ValueKey('profile-data-export'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Icon(
                  Icons.file_download_outlined,
                  size: sizes.iconSubtitleFontSize,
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
                  child: TextButton.icon(
                    key: const ValueKey('data-export-json'),
                    onPressed: isBusy
                        ? null
                        : () => _onExportDataPressed(context),
                    icon: state.isExportingJson
                        ? SizedBox.square(
                            dimension: sizes.compactIconSize,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            Icons.description_outlined,
                            size: sizes.compactIconSize,
                          ),
                    label: Text(
                      "Export data",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                  ),
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: TextButton.icon(
                    key: const ValueKey('data-export-snapshot'),
                    onPressed: isBusy
                        ? null
                        : () => context
                              .read<BackupCubit>()
                              .exportDatabaseSnapshot(),
                    icon: state.isExportingSnapshot
                        ? SizedBox.square(
                            dimension: sizes.compactIconSize,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            Icons.archive_outlined,
                            size: sizes.compactIconSize,
                          ),
                    label: Text(
                      "Database snapshot",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
