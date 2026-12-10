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
import '../buttons/app_icon_button.dart';

Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool showDragHandle = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    shape: const BeveledRectangleBorder(),
    builder: builder,
  );
}

class AppBottomSheet extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final bool showCloseButton;
  final Key? closeButtonKey;
  final EdgeInsetsGeometry? padding;

  const AppBottomSheet({
    super.key,
    this.title,
    required this.child,
    this.leading,
    this.trailing,
    this.showCloseButton = true,
    this.closeButtonKey,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.85;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Padding(
          padding: padding ?? EdgeInsets.all(sizes.padding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null ||
                  leading != null ||
                  trailing != null ||
                  showCloseButton) ...[
                Row(
                  children: [
                    if (leading != null) Flexible(child: leading!),
                    if (title != null)
                      Expanded(
                        child: Text(
                          title!,
                          textAlign: leading != null
                              ? TextAlign.center
                              : TextAlign.start,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: sizes.subtitleFontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (leading == null)
                      const Spacer(),
                    if (trailing != null) Flexible(child: trailing!),
                    if (showCloseButton)
                      AppIconButton(
                        key: closeButtonKey,
                        icon: Icons.close,
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                  ],
                ),
                SizedBox(height: sizes.halfSpacing),
              ],
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
