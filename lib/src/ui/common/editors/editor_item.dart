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
import 'editor_workspace_scope.dart';

class EditorItem<T> extends StatelessWidget {
  final T Function()? _copy;
  final String title;
  final String summary;
  final EditorFormStyle? _style;
  final String? error;
  final Widget Function(BuildContext, T, ValueChanged<T>)? _form;
  final ValueChanged<T>? _commit;
  final Future<void> Function(BuildContext context)? _onTap;
  final IconData? chevronIcon;
  final bool showChevron;
  final Widget? trailingBadge;
  final int? index;
  final bool isMuted;
  final bool _guardSheetDismiss;
  final bool Function(T value)? _canSubmit;
  final EditorWorkspaceHomeBridge? _workspaceBridge;

  const EditorItem({
    super.key,
    this.error,
    required this._copy,
    required this.title,
    required this.summary,
    required this._style,
    required this._form,
    required this._commit,
    this.chevronIcon,
    this.showChevron = true,
    this.trailingBadge,
    this.index,
    this.isMuted = false,
    this._guardSheetDismiss = false,
    this._canSubmit,
    this._workspaceBridge,
  }) : _onTap = null;

  const EditorItem.action({
    super.key,
    this.error,
    required this.title,
    required this.summary,
    required this._onTap,
    this.chevronIcon,
    this.showChevron = true,
    this.trailingBadge,
    this.index,
    this.isMuted = false,
  }) : _copy = null,
       _style = null,
       _form = null,
       _commit = null,
       _guardSheetDismiss = false,
       _canSubmit = null,
       _workspaceBridge = null;

  Future<void> _edit(BuildContext context) async {
    final onTap = _onTap;
    if (onTap != null) {
      await onTap(context);
      return;
    }
    final result = await openEditorForm<T>(
      context,
      title: title,
      initialValue: _copy!(),
      style: _style!,
      guardSheetDismiss: _guardSheetDismiss,
      canSubmit: _canSubmit,
      workspaceBridge: _workspaceBridge,
      builder: _form!,
    );
    if (result != null && context.mounted) _commit!(result);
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
        if (showChevron) ...[
          SizedBox(width: sizes.halfSpacing),
          Icon(
            chevronIcon ?? Icons.chevron_right,
            size: sizes.iconSm,
            color: colors.textSubtle,
          ),
        ],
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
