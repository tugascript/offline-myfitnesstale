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

import '../../core/design_system/design_system.dart';

final class EditorChoiceOption<T> {
  final String label;
  final T value;
  final Widget? leading;
  final String? subtitle;
  final bool isPrimary;
  final bool isDestructive;
  final bool showLabel;
  final bool enabled;

  const EditorChoiceOption({
    required this.label,
    required this.value,
    this.leading,
    this.subtitle,
    this.isPrimary = false,
    this.isDestructive = false,
    this.showLabel = true,
    this.enabled = true,
  });
}

Future<T?> showEditorChoiceModal<T>(
  BuildContext context, {
  required String title,
  String? message,
  IconData? icon,
  required List<EditorChoiceOption<T>> options,
  bool dismissible = true,
}) {
  return showAppModal<T>(
    context: context,
    barrierDismissible: dismissible,
    builder: (modalContext) {
      final sizes = modalContext.appSizes;
      final colors = modalContext.appColors;
      final hasCards = options.any(
        (option) => option.leading != null || option.subtitle != null,
      );

      return PopScope(
        canPop: dismissible,
        child: AppModal(
          title: title,
          icon: icon,
          canClose: dismissible,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null) ...[
                Text(
                  message,
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    color: colors.textMuted,
                  ),
                ),
                SizedBox(height: sizes.betweenSpacing),
              ],
              for (int i = 0; i < options.length; i++) ...[
                if (i > 0) SizedBox(height: sizes.halfSpacing),
                if (hasCards)
                  _ChoiceOptionCard<T>(option: options[i])
                else if (options[i].isPrimary)
                  AppElevatedButton(
                    label: options[i].label,
                    fullWidth: true,
                    onPressed: options[i].enabled
                        ? () => Navigator.of(modalContext).pop(options[i].value)
                        : null,
                  )
                else
                  AppOutlinedButton(
                    label: options[i].label,
                    fullWidth: true,
                    isDestructive: options[i].isDestructive,
                    onPressed: options[i].enabled
                        ? () => Navigator.of(modalContext).pop(options[i].value)
                        : null,
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _ChoiceOptionCard<T> extends StatelessWidget {
  final EditorChoiceOption<T> option;

  const _ChoiceOptionCard({required this.option});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isEnabled = option.enabled;

    return Semantics(
      button: true,
      enabled: isEnabled,
      child: AppCard(
        fullWidth: true,
        borderColor: colors.borderSubtle,
        padding: EdgeInsets.symmetric(
          horizontal: sizes.padding,
          vertical: sizes.halfPadding + sizes.quarterPadding,
        ),
        onTap: isEnabled ? () => Navigator.of(context).pop(option.value) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: sizes.minTapTarget),
          child: Row(
            children: [
              if (option.leading != null) ...[
                IconTheme.merge(
                  data: isEnabled
                      ? const IconThemeData()
                      : IconThemeData(color: colors.disabled),
                  child: option.leading!,
                ),
                SizedBox(width: sizes.halfSpacing),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (option.showLabel)
                      Text(
                        option.label,
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                          color: isEnabled
                              ? colors.textPrimary
                              : colors.disabled,
                        ),
                      ),
                    if (option.subtitle != null) ...[
                      if (option.showLabel)
                        SizedBox(height: sizes.quarterSpacing),
                      Text(
                        option.subtitle!,
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: isEnabled ? colors.textMuted : colors.disabled,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Icon(
                Icons.chevron_right,
                size: sizes.iconSm,
                color: isEnabled ? colors.textSubtle : colors.disabled,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
