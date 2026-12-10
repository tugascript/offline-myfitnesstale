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

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import 'backup_passkey_modal.dart';

class BackupSettingsConfig extends StatefulWidget {
  final bool isLoading;

  const BackupSettingsConfig({super.key, required this.isLoading});

  @override
  State<BackupSettingsConfig> createState() => _BackupSettingsConfigState();
}

class _BackupSettingsConfigState extends State<BackupSettingsConfig> {
  bool _backupsOn = false;
  BackupSchedule _schedule = BackupSchedule.daily;
  late BackupProvider _provider;
  bool _encrypted = false;

  @override
  void initState() {
    super.initState();
    _provider = defaultTargetPlatform == TargetPlatform.iOS
        ? BackupProvider.iCloud
        : BackupProvider.googleDrive;
  }

  Future<void> _onEncryptedChanged(bool value) async {
    if (widget.isLoading || !_backupsOn) {
      return;
    }

    if (!value) {
      setState(() {
        _encrypted = false;
      });
      return;
    }

    final passkey = await showAppModal<String>(
      context: context,
      builder: (_) => const BackupPasskeyModal(),
    );

    if (passkey != null && passkey.isNotEmpty && mounted) {
      // Passkey will be hashed and persisted once wired to a backup cubit.
      setState(() {
        _encrypted = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final labelWidth = sizes.subtitleFontSize * 9.5;

    return Column(
      key: const ValueKey('profile-backup-settings'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Icon(Icons.backup, size: sizes.subtitleIconSize),
            Text(
              " Backups",
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(width: sizes.halfSpacing),
            Flexible(
              child: Text(
                "(Coming Soon)",
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                "Backups",
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textMuted,
                ),
              ),
            ),
            AppSwitch(
              key: const ValueKey('backup-backups-on'),
              value: _backupsOn,
              // Disabled until backup execution and persistence are implemented.
              enabled: false,
              onChanged: (value) {
                if (!widget.isLoading) {
                  setState(() {
                    _backupsOn = value;
                  });
                }
              },
              thumbSize: sizes.subtitleFontSize,
              padding: EdgeInsets.all(sizes.halfSpacing),
            ),
            SizedBox(width: sizes.halfSpacing),
            Expanded(
              child: KeyedSubtree(
                key: const ValueKey('backup-schedule'),
                child: AppDropdown<BackupSchedule>(
                  key: ValueKey(_schedule),
                  filled: true,
                  value: _schedule,
                  emptyLabel: '',
                  showEmptyValue: false,
                  items: BackupSchedule.values,
                  labelBuilder: _formatSchedule,
                  isLoading: widget.isLoading,
                  enabled: false,
                  prefixIcon: Icon(Icons.schedule, size: sizes.bodyIconSize),
                  onChanged: (schedule) {
                    if (schedule != null) {
                      setState(() {
                        _schedule = schedule;
                      });
                    }
                  },
                  onSaved: (_) {},
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.spacing),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(
                "Provider",
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textMuted,
                ),
              ),
            ),
            Expanded(
              child: KeyedSubtree(
                key: const ValueKey('backup-provider'),
                child: AppDropdown<BackupProvider>(
                  key: ValueKey(_provider),
                  filled: true,
                  value: _provider,
                  emptyLabel: '',
                  showEmptyValue: false,
                  items: BackupProvider.supportedValues(),
                  labelBuilder: _formatProvider,
                  isLoading: widget.isLoading,
                  enabled: false,
                  prefixIcon: Icon(
                    Icons.cloud_outlined,
                    size: sizes.bodyIconSize,
                  ),
                  onChanged: (provider) {
                    if (provider != null) {
                      setState(() {
                        _provider = provider;
                      });
                    }
                  },
                  onSaved: (_) {},
                ),
              ),
            ),
            SizedBox(width: sizes.halfSpacing),
            Tooltip(
              message: "Encrypt backups (coming soon)",
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _encrypted ? Icons.lock : Icons.lock_open,
                    size: sizes.bodyIconSize,
                    color: colors.disabled,
                  ),
                  SizedBox(width: sizes.quarterSpacing),
                  AppSwitch(
                    key: const ValueKey('backup-encrypted'),
                    value: _encrypted,
                    enabled: false,
                    onChanged: _onEncryptedChanged,
                    thumbSize: sizes.subtitleFontSize,
                    padding: EdgeInsets.all(sizes.halfSpacing),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _formatSchedule(BackupSchedule schedule) => switch (schedule) {
    BackupSchedule.daily => 'Daily',
    BackupSchedule.weekly => 'Weekly',
    BackupSchedule.monthly => 'Monthly',
  };

  String _formatProvider(BackupProvider provider) => switch (provider) {
    BackupProvider.googleDrive => 'Google Drive',
    BackupProvider.iCloud => 'iCloud',
    BackupProvider.oneDrive => 'OneDrive',
    BackupProvider.localFile => 'Local File',
    BackupProvider.myFitnessTale => 'My Fitness Tale',
  };
}
