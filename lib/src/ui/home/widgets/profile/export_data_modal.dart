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

import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/themes/colors.dart';
import '../../../core/widgets/layout/app_modal.dart';
import '../../../core/widgets/layout/app_outlined_button.dart';

enum ExportDataFormat { encrypted, compressed, json }

class ExportDataModal extends StatelessWidget {
  final DataDisplaySizesList sizes;

  const ExportDataModal({super.key, required this.sizes});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mutedColor = ThemedColors.themedGrey.fromBrightness(theme.brightness);

    return AppModal(
      sizes: sizes,
      title: 'Export Data',
      icon: Icons.file_download_outlined,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: sizes.modalMaxWidth),
        child: Column(
          key: const ValueKey('export-data-modal'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Choose how to export your fitness data.',
              style: TextStyle(fontSize: sizes.fontSize, color: mutedColor),
            ),
            SizedBox(height: sizes.betweenSpacing),
            AppOutlinedButton(
              key: const ValueKey('export-data-encrypted'),
              sizes: sizes,
              isLoading: false,
              label: 'Encrypted (.emftbackup)',
              icon: Icons.lock_outlined,
              onPressed: () {
                Navigator.of(context).pop(ExportDataFormat.encrypted);
              },
            ),
            SizedBox(height: sizes.spacing),
            AppOutlinedButton(
              key: const ValueKey('export-data-compressed'),
              sizes: sizes,
              isLoading: false,
              label: 'Unencrypted (.umftbackup)',
              icon: Icons.compress,
              onPressed: () {
                Navigator.of(context).pop(ExportDataFormat.compressed);
              },
            ),
            SizedBox(height: sizes.spacing),
            AppOutlinedButton(
              key: const ValueKey('export-data-plain-json'),
              sizes: sizes,
              isLoading: false,
              label: 'Plain JSON (.json)',
              icon: Icons.description_outlined,
              onPressed: () {
                Navigator.of(context).pop(ExportDataFormat.json);
              },
            ),
          ],
        ),
      ),
    );
  }
}
