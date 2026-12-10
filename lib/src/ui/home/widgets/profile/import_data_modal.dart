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

import '../../../core/design_system/design_system.dart';

enum ImportDataSource { localJsonFile }

class ImportDataModal extends StatelessWidget {
  const ImportDataModal({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final driveLabel = isIos ? 'From iCloud' : 'From Google Drive';

    return AppModal(
      title: 'Import Data',
      icon: Icons.file_upload_outlined,
      maxWidth: sizes.modalMaxWidth,
      child: Column(
        key: const ValueKey('import-data-modal'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose a backup file (.emftbackup, .umftbackup, or .json) to restore your fitness data.',
            style: TextStyle(fontSize: sizes.fontSize, color: colors.textMuted),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppOutlinedButton(
            key: const ValueKey('import-data-from-files'),
            isLoading: false,
            label: 'From Files',
            icon: Icons.folder_open_outlined,
            onPressed: () {
              Navigator.of(context).pop(ImportDataSource.localJsonFile);
            },
          ),
          SizedBox(height: sizes.spacing),
          AppOutlinedButton(
            key: const ValueKey('import-data-from-drive'),
            isLoading: false,
            label: driveLabel,
            icon: Icons.cloud_outlined,
            onPressed: null,
          ),
          SizedBox(height: sizes.halfSpacing),
          Text(
            'Cloud backup restore coming soon',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
