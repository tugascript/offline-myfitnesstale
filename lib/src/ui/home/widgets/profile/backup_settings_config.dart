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

    final passkey = await showAppModal<String>(
      context: context,
      builder: (_) => const BackupPasskeyModal(),
    );

    if (passkey != null && passkey.isNotEmpty && mounted) {
      await cubit.toggleBackupEncryption(encrypted: true, passkey: passkey);
    }
  }

  Future<void> _onChangePasskeyPressed() async {
    final cubit = context.read<BackupCubit>();
    if (widget.isLoading || cubit.state.isBusy) return;

    final passkey = await showAppModal<String>(
      context: context,
      builder: (_) => const BackupPasskeyModal(),
    );
    if (passkey != null && passkey.isNotEmpty && mounted) {
      final updated = await cubit.changeBackupPasskey(passkey);
      if (updated && mounted) {
        AppSnackBar.showSuccess(context, 'Backup passkey updated');
      }
    }
  }

  Future<void> _onMissingPasskeyAction(BuildContext context) async {
    final cubit = context.read<BackupCubit>();
    if (widget.isLoading || cubit.state.isBusy) return;

    final passkey = await showAppModal<String>(
      context: context,
      builder: (_) => const BackupPasskeyModal(),
    );
    if (passkey != null && passkey.isNotEmpty && mounted) {
      await cubit.toggleBackupEncryption(encrypted: true, passkey: passkey);
    }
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
        final config = state.config ?? BackupConfigDto.initial(isIos: isIos);
        final isBusy =
            widget.isLoading || state.isBusy || state.isLoadingConfig;
        final controlsEnabled = config.backupsOn && !isBusy;
        final resolvedProvider = supportedProviders.contains(config.provider)
            ? config.provider
            : BackupProvider.defaultForIos(isIos);

        return LayoutBuilder(
          builder: (context, constraints) {
            final stackControls =
                constraints.maxWidth < 360 ||
                MediaQuery.textScalerOf(context).scale(1) >= 1.5;

            return Column(
              key: const ValueKey('profile-backup-settings'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(sizes),
                SizedBox(height: sizes.halfSpacing),
                _buildBackupsToggleRow(
                  context: context,
                  sizes: sizes,
                  colors: colors,
                  config: config,
                  state: state,
                  isBusy: isBusy,
                  controlsEnabled: controlsEnabled,
                  stackControls: stackControls,
                ),
                SizedBox(height: sizes.spacing),
                _buildProviderRow(
                  context: context,
                  sizes: sizes,
                  colors: colors,
                  config: config,
                  state: state,
                  supportedProviders: supportedProviders,
                  resolvedProvider: resolvedProvider,
                  isBusy: isBusy,
                  controlsEnabled: controlsEnabled,
                  stackControls: stackControls,
                ),
                if (config.backupsOn) ...[
                  SizedBox(height: sizes.spacing),
                  _buildDestinationControls(
                    context: context,
                    sizes: sizes,
                    colors: colors,
                    config: config,
                    resolvedProvider: resolvedProvider,
                    isBusy: isBusy,
                    controlsEnabled: controlsEnabled,
                    stackControls: stackControls,
                  ),
                  if (config.encrypted) ...[
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      key: const ValueKey('backup-change-passkey'),
                      isDense: true,
                      uppercase: false,
                      icon: Icons.key,
                      label: 'Change passkey',
                      onPressed: isBusy ? null : _onChangePasskeyPressed,
                    ),
                  ],
                  SizedBox(height: sizes.halfSpacing),
                  _buildStatusSection(
                    context: context,
                    sizes: sizes,
                    colors: colors,
                    config: config,
                    state: state,
                    isBusy: isBusy,
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildHeader(AppSizes sizes) => Row(
    mainAxisAlignment: MainAxisAlignment.start,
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
  );

  Widget _buildSettingLabel(
    String text,
    AppSizes sizes,
    AppColorsExtension colors, {
    required bool stackControls,
  }) {
    final label = Text(
      text,
      style: TextStyle(
        fontSize: sizes.subtitleFontSize,
        fontWeight: FontWeight.w600,
        color: colors.textMuted,
      ),
    );
    if (stackControls) {
      return label;
    }
    return SizedBox(width: sizes.settingsLabelWidth, child: label);
  }

  Widget _buildBackupsToggleRow({
    required BuildContext context,
    required AppSizes sizes,
    required AppColorsExtension colors,
    required BackupConfigDto config,
    required BackupState state,
    required bool isBusy,
    required bool controlsEnabled,
    required bool stackControls,
  }) {
    final switchControl = AppSwitch(
      key: const ValueKey('backup-backups-on'),
      value: config.backupsOn,
      enabled: !isBusy,
      onChanged: (value) {
        context.read<BackupCubit>().toggleBackupsOn(value);
      },
      thumbSize: sizes.subtitleFontSize,
      padding: EdgeInsets.all(sizes.halfSpacing),
    );
    final scheduleDropdown = Expanded(
      child: KeyedSubtree(
        key: const ValueKey('backup-schedule'),
        child: AppDropdown<BackupSchedule>(
          key: ValueKey(config.schedule),
          filled: true,
          value: config.schedule,
          emptyLabel: '',
          showEmptyValue: false,
          items: BackupSchedule.values,
          labelBuilder: _formatSchedule,
          isLoading: widget.isLoading || state.isLoadingConfig,
          enabled: controlsEnabled,
          prefixIcon: Icon(Icons.schedule, size: sizes.bodyIconSize),
          onChanged: (schedule) {
            if (schedule != null) {
              context.read<BackupCubit>().updateBackupSchedule(schedule);
            }
          },
        ),
      ),
    );
    final label = _buildSettingLabel(
      'Backups',
      sizes,
      colors,
      stackControls: stackControls,
    );

    if (stackControls) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          SizedBox(height: sizes.quarterSpacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              switchControl,
              SizedBox(width: sizes.halfSpacing),
              scheduleDropdown,
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        label,
        switchControl,
        SizedBox(width: sizes.halfSpacing),
        scheduleDropdown,
      ],
    );
  }

  Widget _buildProviderRow({
    required BuildContext context,
    required AppSizes sizes,
    required AppColorsExtension colors,
    required BackupConfigDto config,
    required BackupState state,
    required List<BackupProvider> supportedProviders,
    required BackupProvider resolvedProvider,
    required bool isBusy,
    required bool controlsEnabled,
    required bool stackControls,
  }) {
    final providerDropdown = Expanded(
      child: KeyedSubtree(
        key: const ValueKey('backup-provider'),
        child: AppDropdown<BackupProvider>(
          key: ValueKey(resolvedProvider),
          filled: true,
          value: resolvedProvider,
          emptyLabel: '',
          showEmptyValue: false,
          items: supportedProviders,
          labelBuilder: _formatProvider,
          isLoading: widget.isLoading || state.isLoadingConfig,
          enabled: !isBusy,
          prefixIcon: Icon(Icons.cloud_outlined, size: sizes.bodyIconSize),
          onChanged: (provider) {
            if (provider != null) {
              context.read<BackupCubit>().updateBackupProvider(provider);
            }
          },
        ),
      ),
    );
    final encryptionToggle = Tooltip(
      message: config.backupsOn
          ? 'Encrypt scheduled backups'
          : 'Enable backups to configure encryption',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            config.encrypted ? Icons.lock : Icons.lock_open,
            size: sizes.bodyIconSize,
            color: controlsEnabled ? colors.textPrimary : colors.disabled,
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
    );
    final label = _buildSettingLabel(
      'Provider',
      sizes,
      colors,
      stackControls: stackControls,
    );

    if (stackControls) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          SizedBox(height: sizes.quarterSpacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              providerDropdown,
              SizedBox(width: sizes.halfSpacing),
              encryptionToggle,
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        label,
        providerDropdown,
        SizedBox(width: sizes.halfSpacing),
        encryptionToggle,
      ],
    );
  }

  Widget _buildDestinationControls({
    required BuildContext context,
    required AppSizes sizes,
    required AppColorsExtension colors,
    required BackupConfigDto config,
    required BackupProvider resolvedProvider,
    required bool isBusy,
    required bool controlsEnabled,
    required bool stackControls,
  }) {
    if (!resolvedProvider.isCloudProvider) {
      return Wrap(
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
            onPressed: isBusy
                ? null
                : () => context.read<BackupCubit>().pickLocalBackupFolder(),
          ),
        ],
      );
    }

    final label = _buildSettingLabel(
      'Wi-Fi only',
      sizes,
      colors,
      stackControls: stackControls,
    );
    final wifiSwitch = AppSwitch(
      key: const ValueKey('backup-wifi-only'),
      value: config.wifiOnly,
      enabled: controlsEnabled,
      onChanged: (value) {
        context.read<BackupCubit>().toggleWifiOnly(value);
      },
      thumbSize: sizes.subtitleFontSize,
      padding: EdgeInsets.all(sizes.halfSpacing),
    );
    final summary = Text(
      _formatDestinationSummary(resolvedProvider, config),
      overflow: TextOverflow.ellipsis,
      maxLines: 2,
      style: TextStyle(fontSize: sizes.smallFontSize, color: colors.textSubtle),
    );

    if (stackControls) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          SizedBox(height: sizes.quarterSpacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              wifiSwitch,
              SizedBox(width: sizes.halfSpacing),
              Expanded(child: summary),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        label,
        wifiSwitch,
        SizedBox(width: sizes.halfSpacing),
        Expanded(child: summary),
      ],
    );
  }

  Widget _buildStatusSection({
    required BuildContext context,
    required AppSizes sizes,
    required AppColorsExtension colors,
    required BackupConfigDto config,
    required BackupState state,
    required bool isBusy,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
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
                : () => _handleErrorAction(context, config.lastErrorCode),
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
        onPressed: isBusy
            ? null
            : () => context.read<BackupCubit>().runBackupNow(),
      ),
      if (state.isRunningScheduledBackup) ...[
        SizedBox(height: sizes.halfSpacing),
        const AppLinearProgressBar(
          key: ValueKey('backup-now-progress'),
          value: null,
        ),
      ],
    ],
  );

  String _errorActionLabel(BackupErrorCode? code) => switch (code) {
    BackupErrorCode.authRequired => 'Reconnect',
    BackupErrorCode.folderAccessLost => 'Choose folder',
    BackupErrorCode.passkeyMissing => 'Set passkey',
    _ => 'Retry',
  };

  void _handleErrorAction(BuildContext context, BackupErrorCode? code) {
    final cubit = context.read<BackupCubit>();
    switch (code) {
      case BackupErrorCode.authRequired:
        cubit.reconnectBackupProvider();
      case BackupErrorCode.folderAccessLost:
        cubit.pickLocalBackupFolder();
      case BackupErrorCode.passkeyMissing:
        _onMissingPasskeyAction(context);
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
    return switch (provider) {
      BackupProvider.googleDrive => 'My Fitness Tale Backups',
      BackupProvider.iCloud => 'iCloud Drive • My Fitness Tale',
      _ => '',
    };
  }

  String _formatLastBackupSummary(BackupConfigDto config) {
    final last = config.lastCompletedBackup;
    if (last == null || last.finishedAt == null) {
      return 'No backups yet';
    }
    final local = last.finishedAt!.toLocal();
    final formatted = DateFormat.yMMMd().add_jm().format(local);
    final mode = last.encrypted ? 'Encrypted' : 'Compressed';
    return 'Last backup: $formatted • $mode';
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
