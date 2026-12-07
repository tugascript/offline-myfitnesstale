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

import '../sizes/data_display_sizes.dart';
import '../sizes/screen_size.dart';
import './layout/app_modal.dart';

class ConfirmationDialog extends StatelessWidget {
  final String title;
  final String content;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final bool isDestructive;
  final IconData? icon;
  final DataDisplaySizesList? sizes;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.content,
    required this.onConfirm,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.isDestructive = false,
    this.icon,
    this.sizes,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (icon != null || isDestructive) {
      final resolvedSizes =
          sizes ??
          DataDisplaySizes.getDataDisplaySizes(
            BreakPoint.fromContext(context).screenSize,
          );
      return AppModal(
        sizes: resolvedSizes,
        title: title.toUpperCase(),
        icon: icon ?? Icons.delete,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: resolvedSizes.modalMaxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(content, style: TextStyle(fontSize: resolvedSizes.fontSize)),
              SizedBox(height: resolvedSizes.betweenSpacing),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: resolvedSizes.halfSpacing,
                runSpacing: resolvedSizes.halfSpacing,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      cancelLabel.toUpperCase(),
                      style: TextStyle(
                        fontSize: resolvedSizes.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onConfirm();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: isDestructive
                          ? theme.colorScheme.error
                          : null,
                    ),
                    child: Text(
                      confirmLabel.toUpperCase(),
                      style: TextStyle(
                        fontSize: resolvedSizes.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: BeveledRectangleBorder(
        side: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5),
      ),
      title: Text(
        title.toUpperCase(),
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Text(content),
      ),
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            cancelLabel.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onConfirm();
          },
          style: TextButton.styleFrom(
            foregroundColor: isDestructive ? theme.colorScheme.error : null,
          ),
          child: Text(
            confirmLabel.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
