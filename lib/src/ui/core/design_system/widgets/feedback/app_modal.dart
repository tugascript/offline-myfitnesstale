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

Future<T?> showAppModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    builder: builder,
  );
}

class AppModal extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Key? closeButtonKey;
  final bool canClose;
  final Widget child;
  final bool scrollable;
  final double? maxWidth;
  final bool compact;

  const AppModal({
    super.key,
    required this.title,
    this.icon,
    this.closeButtonKey,
    this.canClose = true,
    required this.child,
    this.scrollable = true,
    this.maxWidth,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final body = Padding(
      padding: compact
          ? EdgeInsets.all(sizes.halfPadding)
          : EdgeInsets.symmetric(
              vertical: sizes.doublePadding,
              horizontal: sizes.padding,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: compact ? sizes.subtitleIconSize : sizes.titleIconSize,
                ),
                SizedBox(width: sizes.halfSpacing),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: compact
                        ? sizes.subtitleFontSize
                        : sizes.titleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: compact ? 1 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  softWrap: !compact,
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Semantics(
                button: true,
                enabled: canClose,
                label: 'Close',
                child: InkWell(
                  key: closeButtonKey,
                  canRequestFocus: canClose,
                  onTap: canClose
                      ? () {
                          if (context.mounted) {
                            Navigator.of(context).maybePop();
                          }
                        }
                      : null,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: sizes.minTapTarget,
                      minHeight: sizes.minTapTarget,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Icon(
                        Icons.close,
                        size: compact
                            ? sizes.subtitleIconSize
                            : sizes.titleIconSize,
                        color: canClose ? null : colors.disabled,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? sizes.halfSpacing : sizes.betweenSpacing),
          if (scrollable) child else Flexible(child: child),
        ],
      ),
    );

    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.85;
    final constrainedBody = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxWidth ?? sizes.modalMaxWidth,
        maxHeight: scrollable ? double.infinity : maxDialogHeight,
      ),
      child: body,
    );

    return Dialog(
      backgroundColor: theme.cardColor,
      shape: BeveledRectangleBorder(
        side: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5),
      ),
      insetPadding: EdgeInsets.all(sizes.margins),
      child: scrollable
          ? SingleChildScrollView(child: constrainedBody)
          : constrainedBody,
    );
  }
}
