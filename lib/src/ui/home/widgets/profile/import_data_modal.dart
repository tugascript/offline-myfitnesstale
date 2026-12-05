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

import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/themes/colors.dart';
import '../../../core/widgets/layout/app_modal.dart';
import '../../../core/widgets/layout/app_outlined_button.dart';

enum ImportDataSource { localJsonFile }

class ImportDataModal extends StatelessWidget {
  final DataDisplaySizesList sizes;

  const ImportDataModal({super.key, required this.sizes});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mutedColor = ThemedColors.themedGrey.fromBrightness(theme.brightness);
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final driveLabel = isIos ? 'From iCloud' : 'From Google Drive';

    return AppModal(
      sizes: sizes,
      child: Column(
        key: const ValueKey('import-data-modal'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.file_upload_outlined, size: sizes.titleIconSize),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: Text(
                  'Import Data',
                  style: TextStyle(
                    fontSize: sizes.titleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          Text(
            'Choose a JSON export file to restore your fitness data.',
            style: TextStyle(fontSize: sizes.fontSize, color: mutedColor),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppOutlinedButton(
            key: const ValueKey('import-data-from-files'),
            sizes: sizes,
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
            sizes: sizes,
            isLoading: false,
            label: driveLabel,
            icon: Icons.cloud_outlined,
            onPressed: null,
          ),
          SizedBox(height: sizes.halfSpacing),
          Text(
            'Cloud backup restore coming soon',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: sizes.smallFontSize, color: mutedColor),
          ),
        ],
      ),
    );
  }
}
