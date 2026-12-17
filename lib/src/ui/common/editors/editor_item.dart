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
  final T Function() copy;
  final String title;
  final String summary;
  final bool sheet;
  final String? error;
  final Widget Function(BuildContext, T, ValueChanged<T>) form;
  final ValueChanged<T> commit;
  final bool framed;
  final bool showChevron;
  final Widget? leadingBadge;

  const EditorItem({
    super.key,
    this.error,
    required this.copy,
    required this.title,
    required this.summary,
    required this.sheet,
    required this.form,
    required this.commit,
    this.framed = true,
    this.showChevron = false,
    this.leadingBadge,
  });

  Future<void> _edit(BuildContext context) async {
    final result = await openEditorForm<T>(
      context,
      title: title,
      initialValue: copy(),
      sheet: sheet,
      builder: form,
    );
    if (result != null && context.mounted) commit(result);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leadingBadge != null)
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              leadingBadge!,
              Text(
                title,
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ],
          )
        else
          Text(
            title,
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        SizedBox(height: sizes.quarterSpacing),
        Text(
          summary,
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            color: colors.textMuted,
            height: 1.35,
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

    final row = showChevron
        ? Row(
            children: [
              Expanded(child: body),
              SizedBox(width: sizes.halfSpacing),
              Icon(
                Icons.chevron_right,
                size: sizes.iconSm,
                color: colors.textSubtle,
              ),
            ],
          )
        : body;

    if (framed) {
      return AppCard(
        fullWidth: true,
        borderColor: error != null ? colors.danger : colors.borderSubtle,
        padding: EdgeInsets.all(sizes.padding),
        onTap: () => _edit(context),
        child: row,
      );
    }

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
