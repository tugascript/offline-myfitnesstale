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

import '../../../../data/services/diagnostics/local_crash_log_service.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/crash_logs_cubit.dart';
import '../../view_models/states/backup_state.dart';
import '../../view_models/states/crash_logs_state.dart';

/// Compact local-only diagnostics control allowing users to export or delete
/// sanitized crash logs stored on-device (zero remote telemetry).
class CrashLogsSection extends StatelessWidget {
  final bool isLoading;

  const CrashLogsSection({super.key, required this.isLoading});

  Future<void> _exportLogs(BuildContext context) async {
    final result = await context.read<CrashLogsCubit>().exportCrashLogs();
    if (!context.mounted) return;
    switch (result) {
      case CrashLogExportResult.exported:
        AppSnackBar.showSuccess(context, 'Crash logs exported');
      case CrashLogExportResult.cancelled:
        AppSnackBar.showInfo(context, 'Crash log export cancelled');
      case CrashLogExportResult.empty:
        AppSnackBar.showInfo(context, 'No crash logs recorded');
      case null:
        AppSnackBar.showError(context, 'Failed to export crash logs');
    }
  }

  Future<void> _clearLogs(BuildContext context) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Clear Crash Logs',
      content: 'Delete all locally saved crash diagnostic logs?',
      confirmLabel: 'Clear',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    final cleared = await context.read<CrashLogsCubit>().clearCrashLogs();
    if (!context.mounted) return;
    if (cleared) {
      AppSnackBar.showSuccess(context, 'Crash logs cleared');
    } else {
      AppSnackBar.showError(context, 'Failed to clear some crash logs');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return BlocBuilder<CrashLogsCubit, CrashLogsState>(
      builder: (context, crashState) {
        return BlocSelector<BackupCubit, BackupState, bool>(
          selector: (state) => state.isBusy,
          builder: (context, isBackupBusy) {
            final isBusy = isLoading || crashState.isWorking || isBackupBusy;

            return Column(
              key: const ValueKey('profile-crash-logs'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.bug_report_outlined,
                      size: sizes.subtitleIconSize,
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    Flexible(
                      child: Text(
                        'Diagnostics',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizes.quarterSpacing),
                Text(
                  'Sanitized crash logs stay strictly on your device.',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textSubtle,
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final exportButton = AppTextButton(
                      key: const ValueKey('crash-logs-export'),
                      onPressed: isBusy ? null : () => _exportLogs(context),
                      isLoading: isBusy,
                      isDense: true,
                      uppercase: false,
                      icon: Icons.upload_file_outlined,
                      label: 'Export logs',
                    );
                    final clearButton = AppTextButton(
                      key: const ValueKey('crash-logs-clear'),
                      onPressed: isBusy ? null : () => _clearLogs(context),
                      isLoading: isBusy,
                      isDense: true,
                      uppercase: false,
                      icon: Icons.delete_outline,
                      label: 'Clear logs',
                    );

                    final stackVertically =
                        constraints.maxWidth < 340 || textScale >= 1.5;
                    if (stackVertically) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          exportButton,
                          SizedBox(height: sizes.quarterSpacing),
                          clearButton,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: exportButton),
                        SizedBox(width: sizes.halfSpacing),
                        Expanded(child: clearButton),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}
