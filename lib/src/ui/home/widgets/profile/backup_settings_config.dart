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
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/backup/dtos/backup_config_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/backup_cubit.dart';
import '../../view_models/states/backup_state.dart';
import 'backup_passkey_modal.dart';

class BackupSettingsConfig extends StatefulWidget {
  final bool isLoading;

  const BackupSettingsConfig({super.key, required this.isLoading});

  @override
  State<BackupSettingsConfig> createState() => _BackupSettingsConfigState();
}

class _BackupSettingsConfigState extends State<BackupSettingsConfig> {
  static final DateFormat _lastBackupDateFormat = DateFormat.yMMMd().add_jm();
  int _dropdownRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cubit = context.read<BackupCubit>();
      if (cubit.state.config == null && !cubit.state.isLoadingConfig) {
        cubit.loadBackupConfig();
      }
    });
  }

  Future<String?> _promptPasskey() => showAppModal<String>(
    context: context,
    builder: (_) => const BackupPasskeyModal(),
  );

  Future<void> _promptAndEnableEncryption(BackupCubit cubit) async {
    final passkey = await _promptPasskey();
    if (passkey != null && passkey.isNotEmpty && mounted) {
      await cubit.toggleBackupEncryption(encrypted: true, passkey: passkey);
    }
  }

  Future<void> _onEncryptedChanged(bool value) async {
    final cubit = context.read<BackupCubit>();
    final config = cubit.state.config;
    if (widget.isLoading ||
        cubit.state.isBusy ||
        config == null ||
        !config.backupsOn) {
      return;
    }
    if (!value) {
      await cubit.toggleBackupEncryption(encrypted: false);
      return;
    }
    await _promptAndEnableEncryption(cubit);
  }

  Future<void> _onChangePasskeyPressed() async {
    final cubit = context.read<BackupCubit>();
    if (widget.isLoading || cubit.state.isBusy) return;
    final passkey = await _promptPasskey();
    if (passkey != null && passkey.isNotEmpty && mounted) {
      final updated = await cubit.changeBackupPasskey(passkey);
      if (updated && mounted) {
        AppSnackBar.showSuccess(context, 'Backup passkey updated');
      }
    }
  }

  Widget _buildManagedDropdown<T>({
    required Key subtreeKey,
    required T value,
    required List<T> items,
    required String Function(T) labelBuilder,
    required IconData icon,
    required bool isLoading,
    required bool enabled,
    required bool isSaving,
    required Future<void> Function(T) onSelected,
    required T? Function(BackupConfigDto?) readPersisted,
  }) {
    final sizes = context.appSizes;
    final cubit = context.read<BackupCubit>();
    return KeyedSubtree(
      key: subtreeKey,
      child: AppDropdown<T>(
        key: ValueKey((value, isSaving, _dropdownRevision)),
        filled: true,
        value: value,
        emptyLabel: '',
        showEmptyValue: false,
        items: items,
        labelBuilder: labelBuilder,
        isLoading: isLoading,
        enabled: enabled,
        prefixIcon: Icon(icon, size: sizes.bodyIconSize),
        onChanged: (selected) async {
          if (selected == null) return;
          await onSelected(selected);
          if (mounted && readPersisted(cubit.state.config) != selected) {
            setState(() => _dropdownRevision++);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final supportedProviders = BackupProvider.supportedValuesForIos(isIos);

    return BlocConsumer<BackupCubit, BackupState>(
      buildWhen: (previous, current) =>
          previous.config != current.config ||
          previous.isLoadingConfig != current.isLoadingConfig ||
          previous.isSavingConfig != current.isSavingConfig ||
          previous.isRunningScheduledBackup !=
              current.isRunningScheduledBackup ||
          previous.isBusy != current.isBusy,
      listenWhen: (previous, current) =>
          (previous.isRunningScheduledBackup &&
              !current.isRunningScheduledBackup) ||
          (previous.isSavingConfig &&
              !current.isSavingConfig &&
              current.error != null),
      listener: (context, state) {
        final error = state.error;
        if (error != null) {
          AppSnackBar.showError(context, error.description);
          return;
        }
        if (state.lastScheduledBackup != null &&
            !state.isRunningScheduledBackup) {
          AppSnackBar.showSuccess(context, 'Backup completed');
        }
      },
      builder: (context, state) {
        final cubit = context.read<BackupCubit>();
        final config = state.config ?? BackupConfigDto.initial(isIos: isIos);
        final isBusy =
            widget.isLoading || state.isBusy || state.isLoadingConfig;
        final isLoadingField = widget.isLoading || state.isLoadingConfig;
        final controlsEnabled = config.backupsOn && !isBusy;
        final resolvedProvider = supportedProviders.contains(config.provider)
            ? config.provider
            : BackupProvider.defaultForIos(isIos);

        return LayoutBuilder(
          builder: (context, constraints) {
            final stackControls =
                constraints.maxWidth <
                    sizes.settingsLabelWidth + sizes.formFieldMinWidth ||
                MediaQuery.textScalerOf(context).scale(1) >= 1.5;

            return Column(
              key: const ValueKey('profile-backup-settings'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.backup, size: sizes.subtitleIconSize),
                    Flexible(
                      child: Text(
                        ' Backups',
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
                _BackupSettingRow(
                  label: 'Backups',
                  stackControls: stackControls,
                  leading: AppSwitch(
                    key: const ValueKey('backup-backups-on'),
                    value: config.backupsOn,
                    enabled: !isBusy,
                    onChanged: cubit.toggleBackupsOn,
                    thumbSize: sizes.subtitleFontSize,
                    padding: EdgeInsets.all(sizes.halfSpacing),
                  ),
                  trailing: Expanded(
                    child: _buildManagedDropdown<BackupSchedule>(
                      subtreeKey: const ValueKey('backup-schedule'),
                      value: config.schedule,
                      items: BackupSchedule.values,
                      labelBuilder: (s) => s.displayName,
                      icon: Icons.schedule,
                      isLoading: isLoadingField,
                      enabled: controlsEnabled,
                      isSaving: state.isSavingConfig,
                      onSelected: cubit.updateBackupSchedule,
                      readPersisted: (c) => c?.schedule,
                    ),
                  ),
                ),
                SizedBox(height: sizes.spacing),
                _BackupSettingRow(
                  label: 'Provider',
                  stackControls: stackControls,
                  leading: Expanded(
                    child: _buildManagedDropdown<BackupProvider>(
                      subtreeKey: const ValueKey('backup-provider'),
                      value: resolvedProvider,
                      items: supportedProviders,
                      labelBuilder: (p) => p.displayName,
                      icon: Icons.cloud_outlined,
                      isLoading: isLoadingField,
                      enabled: !isBusy,
                      isSaving: state.isSavingConfig,
                      onSelected: cubit.updateBackupProvider,
                      readPersisted: (c) => c?.provider,
                    ),
                  ),
                  trailing: Tooltip(
                    message: config.backupsOn
                        ? 'Encrypt scheduled backups'
                        : 'Enable backups to configure encryption',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          config.encrypted ? Icons.lock : Icons.lock_open,
                          size: sizes.bodyIconSize,
                          color: controlsEnabled
                              ? colors.textPrimary
                              : colors.disabled,
                        ),
                        SizedBox(width: sizes.quarterSpacing),
                        AppSwitch(
                          key: const ValueKey('backup-encrypted'),
                          value: config.encrypted,
                          enabled: controlsEnabled,
                          onChanged: _onEncryptedChanged,
                          thumbSize: sizes.subtitleFontSize,
                          padding: EdgeInsets.all(sizes.halfSpacing),
                        ),
                      ],
                    ),
                  ),
                ),
                if (config.backupsOn) ...[
                  SizedBox(height: sizes.spacing),
                  _ActiveBackupSection(
                    config: config,
                    resolvedProvider: resolvedProvider,
                    stackControls: stackControls,
                    controlsEnabled: controlsEnabled,
                    isBusy: isBusy,
                    isRunningScheduledBackup: state.isRunningScheduledBackup,
                    onChangePasskeyPressed: _onChangePasskeyPressed,
                    onPromptEnableEncryption: () => config.encrypted
                        ? _onChangePasskeyPressed()
                        : _promptAndEnableEncryption(cubit),
                    lastBackupDateFormat: _lastBackupDateFormat,
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _ActiveBackupSection extends StatelessWidget {
  final BackupConfigDto config;
  final BackupProvider resolvedProvider;
  final bool stackControls;
  final bool controlsEnabled;
  final bool isBusy;
  final bool isRunningScheduledBackup;
  final VoidCallback onChangePasskeyPressed;
  final VoidCallback onPromptEnableEncryption;
  final DateFormat lastBackupDateFormat;

  const _ActiveBackupSection({
    required this.config,
    required this.resolvedProvider,
    required this.stackControls,
    required this.controlsEnabled,
    required this.isBusy,
    required this.isRunningScheduledBackup,
    required this.onChangePasskeyPressed,
    required this.onPromptEnableEncryption,
    required this.lastBackupDateFormat,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final cubit = context.read<BackupCubit>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!resolvedProvider.isCloudProvider)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              Text(
                config.destinationLabel ?? 'No folder selected',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textSubtle,
                ),
              ),
              AppTextButton(
                key: const ValueKey('backup-choose-folder'),
                isDense: true,
                uppercase: false,
                icon: Icons.folder_open_outlined,
                label: 'Choose folder',
                onPressed: isBusy ? null : cubit.pickLocalBackupFolder,
              ),
            ],
          )
        else
          _BackupSettingRow(
            label: 'Wi-Fi only',
            stackControls: stackControls,
            leading: AppSwitch(
              key: const ValueKey('backup-wifi-only'),
              value: config.wifiOnly,
              enabled: controlsEnabled,
              onChanged: cubit.toggleWifiOnly,
              thumbSize: sizes.subtitleFontSize,
              padding: EdgeInsets.all(sizes.halfSpacing),
            ),
            trailing: Expanded(
              child: Text(
                _formatDestinationSummary(resolvedProvider, config),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textSubtle,
                ),
              ),
            ),
          ),
        if (config.encrypted) ...[
          SizedBox(height: sizes.halfSpacing),
          AppTextButton(
            key: const ValueKey('backup-change-passkey'),
            isDense: true,
            uppercase: false,
            icon: Icons.key,
            label: 'Change passkey',
            onPressed: isBusy ? null : onChangePasskeyPressed,
          ),
        ],
        SizedBox(height: sizes.halfSpacing),
        if (config.lastError != null) ...[
          AppCallout(
            key: const ValueKey('backup-error-callout'),
            tone: AppCalloutTone.danger,
            icon: Icons.error_outline,
            message: config.lastError!,
            action: AppTextButton(
              key: const ValueKey('backup-error-action'),
              isDense: true,
              uppercase: false,
              label: _errorActionLabel(config.lastErrorCode),
              onPressed: isBusy
                  ? null
                  : () => _handleErrorAction(cubit, config.lastErrorCode),
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
        ] else ...[
          Text(
            key: const ValueKey('backup-status-summary'),
            _formatLastBackupSummary(config),
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
        ],
        AppOutlinedButton(
          key: const ValueKey('backup-now-button'),
          isLoading: isBusy,
          icon: Icons.backup_outlined,
          label: 'Back up now',
          onPressed: isBusy ? null : cubit.runBackupNow,
        ),
        if (isRunningScheduledBackup) ...[
          SizedBox(height: sizes.halfSpacing),
          const AppLinearProgressBar(
            key: ValueKey('backup-now-progress'),
            value: null,
          ),
        ],
      ],
    );
  }

  String _errorActionLabel(BackupErrorCode? code) => switch (code) {
    BackupErrorCode.authRequired => 'Reconnect',
    BackupErrorCode.folderAccessLost => 'Choose folder',
    BackupErrorCode.passkeyMissing => 'Set passkey',
    _ => 'Retry',
  };

  void _handleErrorAction(BackupCubit cubit, BackupErrorCode? code) {
    switch (code) {
      case BackupErrorCode.authRequired:
        cubit.reconnectBackupProvider();
      case BackupErrorCode.folderAccessLost:
        cubit.pickLocalBackupFolder();
      case BackupErrorCode.passkeyMissing:
        onPromptEnableEncryption();
      default:
        cubit.runBackupNow();
    }
  }

  String _formatDestinationSummary(
    BackupProvider provider,
    BackupConfigDto config,
  ) {
    if (config.destinationLabel != null &&
        config.destinationLabel!.isNotEmpty) {
      return config.destinationLabel!;
    }
    return provider.defaultDestinationLabel;
  }

  String _formatLastBackupSummary(BackupConfigDto config) {
    final last = config.lastCompletedBackup;
    if (last == null || last.finishedAt == null) return 'No backups yet';
    final formatted = lastBackupDateFormat.format(last.finishedAt!.toLocal());
    final mode = last.encrypted ? 'Encrypted' : 'Compressed';
    return 'Last backup: $formatted • $mode';
  }
}

class _BackupSettingRow extends StatelessWidget {
  final String label;
  final bool stackControls;
  final Widget leading;
  final Widget trailing;

  const _BackupSettingRow({
    required this.label,
    required this.stackControls,
    required this.leading,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final labelWidget = Text(
      label,
      style: TextStyle(
        fontSize: sizes.subtitleFontSize,
        fontWeight: FontWeight.w600,
        color: colors.textMuted,
      ),
    );
    final controls = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        leading,
        SizedBox(width: sizes.halfSpacing),
        trailing,
      ],
    );
    if (stackControls) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          labelWidget,
          SizedBox(height: sizes.quarterSpacing),
          controls,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: sizes.settingsLabelWidth, child: labelWidget),
        Expanded(child: controls),
      ],
    );
  }
}
