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

import '../../tokens/build_context_tokens.dart';
import '../buttons/app_text_button.dart';
import 'app_modal.dart';

Future<bool?> showAppConfirmationDialog({
  required BuildContext context,
  required String title,
  required String content,
  VoidCallback? onConfirm,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool isDestructive = false,
  IconData? icon,
  bool barrierDismissible = true,
}) {
  return showAppModal<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (_) => AppConfirmationDialog(
      title: title,
      content: content,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      onConfirm: onConfirm,
      isDestructive: isDestructive,
      icon: icon,
    ),
  );
}

class AppConfirmationDialog extends StatelessWidget {
  final String title;
  final String content;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback? onConfirm;
  final bool isDestructive;
  final IconData? icon;

  const AppConfirmationDialog({
    super.key,
    required this.title,
    required this.content,
    this.onConfirm,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.isDestructive = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppModal(
      title: title.toUpperCase(),
      icon: icon ?? (isDestructive ? Icons.delete : null),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(content, style: TextStyle(fontSize: sizes.fontSize)),
            SizedBox(height: sizes.betweenSpacing),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: sizes.halfSpacing,
              runSpacing: sizes.halfSpacing,
              children: [
                AppTextButton(
                  label: cancelLabel,
                  isDense: true,
                  fontWeight: FontWeight.w600,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                AppTextButton(
                  label: confirmLabel,
                  isDense: true,
                  isDestructive: isDestructive,
                  fontWeight: FontWeight.bold,
                  onPressed: () {
                    Navigator.of(context).pop(true);
                    onConfirm?.call();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
