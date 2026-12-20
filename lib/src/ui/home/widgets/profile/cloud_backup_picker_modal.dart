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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/states/backup_state.dart';

class CloudBackupPickerModal extends StatelessWidget {
  static final DateFormat _dateFormat = DateFormat.yMMMd().add_jm();

  final BackupProvider provider;

  const CloudBackupPickerModal({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final title = '${provider.displayName} Backups';

    return AppModal(
      title: title,
      icon: Icons.cloud_download_outlined,
      child: BlocBuilder<BackupCubit, BackupState>(
        buildWhen: (previous, current) =>
            previous.isListingCloudBackups != current.isListingCloudBackups ||
            previous.cloudBackupsError != current.cloudBackupsError ||
            previous.cloudBackups != current.cloudBackups,
        builder: (context, state) {
          if (state.isListingCloudBackups) {
            return SizedBox(
              key: const ValueKey('cloud-backup-picker-loading'),
              child: AppSkeleton.listPlaceholder(itemCount: 3),
            );
          }

          final error = state.cloudBackupsError;
          if (error != null) {
            return Column(
              key: const ValueKey('cloud-backup-picker-error'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppErrorState(
                  title: 'Unable to load backups',
                  description: error.description,
                  icon: Icons.cloud_off_outlined,
                ),
                SizedBox(height: sizes.spacing),
                AppOutlinedButton(
                  key: const ValueKey('cloud-backup-picker-retry'),
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: () {
                    context.read<BackupCubit>().loadCloudBackupsForRestore(
                      provider,
                    );
                  },
                ),
              ],
            );
          }

          if (state.cloudBackups.isEmpty) {
            return AppEmptyState(
              key: const ValueKey('cloud-backup-picker-empty'),
              title: 'No Backups Found',
              subtitle: 'No backups were found in ${provider.displayName}.',
              icon: Icons.cloud_queue,
            );
          }

          return Column(
            key: const ValueKey('cloud-backup-picker-list'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select a backup to restore your data:',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textMuted,
                ),
              ),
              SizedBox(height: sizes.spacing),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: state.cloudBackups.length,
                  separatorBuilder: (_, _) =>
                      SizedBox(height: sizes.halfSpacing),
                  itemBuilder: (context, index) {
                    final file = state.cloudBackups[index];
                    return _CloudBackupListItem(
                      file: file,
                      dateFormat: _dateFormat,
                      onTap: () => Navigator.of(context).pop(file),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CloudBackupListItem extends StatelessWidget {
  final RemoteBackupFileDto file;
  final DateFormat dateFormat;
  final VoidCallback onTap;

  const _CloudBackupListItem({
    required this.file,
    required this.dateFormat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final formattedDate = dateFormat.format(file.modifiedAt.toLocal());
    final formattedSize = _formatBytes(file.sizeBytes);

    return AppCard.listItem(
      key: ValueKey('cloud-backup-item-${file.id}'),
      onTap: onTap,
      children: [
        Wrap(
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              formattedDate,
              style: TextStyle(
                fontSize: sizes.fontSize,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            AppBadge(
              label: file.isEncrypted ? 'Encrypted' : 'Compressed',
              icon: file.isEncrypted ? Icons.lock : Icons.archive_outlined,
              color: file.isEncrypted ? colors.primaryEmphasis : colors.info,
              isCompact: true,
            ),
          ],
        ),
        SizedBox(height: sizes.quarterSpacing),
        Text(
          formattedSize,
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            color: colors.textSubtle,
          ),
        ),
      ],
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).ceil();
      return '$kb KB';
    }
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}
