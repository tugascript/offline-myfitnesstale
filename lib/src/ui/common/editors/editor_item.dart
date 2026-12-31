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
import 'editor_form_route.dart';

class EditorItem<T> extends StatelessWidget {
  final T Function()? copy;
  final String title;
  final String summary;
  final EditorFormStyle? style;
  final String? error;
  final Widget Function(BuildContext, T, ValueChanged<T>)? form;
  final ValueChanged<T>? commit;
  final Future<void> Function(BuildContext context)? onTap;
  final IconData? chevronIcon;
  final Widget? trailingBadge;
  final int? index;
  final bool isMuted;
  final bool guardSheetDismiss;
  final bool Function(T value)? canSubmit;

  const EditorItem({
    super.key,
    this.error,
    this.copy,
    required this.title,
    required this.summary,
    this.style,
    this.form,
    this.commit,
    this.onTap,
    this.chevronIcon,
    this.trailingBadge,
    this.index,
    this.isMuted = false,
    this.guardSheetDismiss = false,
    this.canSubmit,
  }) : assert(
         (onTap != null &&
                 copy == null &&
                 style == null &&
                 form == null &&
                 commit == null &&
                 !guardSheetDismiss &&
                 canSubmit == null) ||
             (onTap == null &&
                 copy != null &&
                 style != null &&
                 form != null &&
                 commit != null),
       );

  Future<void> _edit(BuildContext context) async {
    if (onTap != null) {
      await onTap!(context);
      return;
    }
    final result = await openEditorForm<T>(
      context,
      title: title,
      initialValue: copy!(),
      style: style!,
      guardSheetDismiss: guardSheetDismiss,
      canSubmit: canSubmit,
      builder: form!,
    );
    if (result != null && context.mounted) commit!(result);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final titleWidget = Text(
      title,
      style: TextStyle(
        fontSize: sizes.fontSize,
        fontWeight: FontWeight.w600,
        color: isMuted ? colors.textMuted : colors.textPrimary,
      ),
    );
    final hasTitleRowExtras = index != null || trailingBadge != null;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasTitleRowExtras)
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (index != null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.thirdPadding,
                      vertical: sizes.eighthPadding,
                    ),
                    child: Text(
                      '$index',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        fontWeight: FontWeight.w700,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ),
              titleWidget,
              ?trailingBadge,
            ],
          )
        else
          titleWidget,
        SizedBox(height: sizes.quarterSpacing),
        Text(
          summary,
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            color: isMuted ? colors.textSubtle : colors.textMuted,
            height: 1.4,
          ),
        ),
        if (error != null) ...[
          SizedBox(height: sizes.quarterSpacing),
          Row(
            children: [
              Icon(
                Icons.error_outline,
                size: sizes.iconXs,
                color: colors.danger,
              ),
              SizedBox(width: sizes.quarterSpacing),
              Expanded(
                child: Text(
                  error!,
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );

    final row = Row(
      children: [
        Expanded(child: body),
        SizedBox(width: sizes.halfSpacing),
        Icon(
          chevronIcon ?? Icons.chevron_right,
          size: sizes.iconSm,
          color: colors.textSubtle,
        ),
      ],
    );

    return InkWell(
      onTap: () => _edit(context),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: sizes.halfPadding,
          vertical: sizes.halfPadding + sizes.quarterPadding,
        ),
        child: row,
      ),
    );
  }
}
