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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/profile/dtos/reminders_config_dto.dart';
import '../../../../data/repositories/profile/dtos/system_dto.dart';
import '../../../../data/repositories/seeds/dtos/seed_pack_status_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import 'about_section.dart';
import 'app_settings_config.dart';
import 'backup_settings_config.dart';
import 'crash_logs_section.dart';
import 'data_export.dart';
import 'reminders_settings_config.dart';
import 'seed_packs_settings_config.dart';

class SettingsConfig extends StatefulWidget {
  final int profileId;
  final SystemDto system;
  final RemindersConfigDto remindersConfig;
  final List<SeedPackStatusDto> seedPackStatuses;
  final SeedPack? installingSeedPack;
  final bool isLoading;

  const SettingsConfig({
    super.key,
    required this.profileId,
    required this.system,
    required this.remindersConfig,
    this.seedPackStatuses = const [],
    this.installingSeedPack,
    required this.isLoading,
  });

  @override
  State<SettingsConfig> createState() => _SettingsConfigState();
}

class _SettingsConfigState extends State<SettingsConfig> {
  static const int _maxStage = 4;
  int _mountedStage = 0;

  @override
  void initState() {
    super.initState();
    _scheduleNextStage();
  }

  void _scheduleNextStage() {
    if (_mountedStage >= _maxStage) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _mountedStage >= _maxStage) return;
      setState(() => _mountedStage++);
      _scheduleNextStage();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isBusy = widget.isLoading || widget.installingSeedPack != null;

    return AppSection(
      title: "Settings",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSettingsConfig(isLoading: isBusy, system: widget.system),
          if (_mountedStage >= 1) ...[
            SizedBox(height: sizes.spacing),
            RemindersSettingsConfig(
              isLoading: isBusy,
              profileId: widget.profileId,
              remindersConfig: widget.remindersConfig,
            ),
          ],
          if (_mountedStage >= 2) ...[
            SizedBox(height: sizes.spacing),
            SeedPacksSettingsConfig(
              isLoading: widget.isLoading,
              seedPackStatuses: widget.seedPackStatuses,
              installingSeedPack: widget.installingSeedPack,
            ),
          ],
          if (_mountedStage >= 3) ...[
            SizedBox(height: sizes.spacing),
            BackupSettingsConfig(isLoading: isBusy),
          ],
          if (_mountedStage >= 4) ...[
            SizedBox(height: sizes.spacing),
            DataExport(isLoading: isBusy),
            SizedBox(height: sizes.spacing),
            CrashLogsSection(isLoading: isBusy),
            SizedBox(height: sizes.spacing),
            const AboutSection(),
          ],
        ],
      ),
    );
  }
}
