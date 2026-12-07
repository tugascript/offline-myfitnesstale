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

import '../../sizes/data_display_sizes.dart';

class AppModal extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final String title;
  final IconData? icon;
  final Key? closeButtonKey;
  final bool canClose;
  final Widget child;

  const AppModal({
    super.key,
    required this.sizes,
    required this.title,
    this.icon,
    this.closeButtonKey,
    this.canClose = true,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      backgroundColor: theme.cardColor,
      shape: BeveledRectangleBorder(
        side: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5),
      ),
      insetPadding: EdgeInsets.all(sizes.margins),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: sizes.padding * 2,
            horizontal: sizes.padding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: sizes.titleIconSize),
                    SizedBox(width: sizes.halfSpacing),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: sizes.titleFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                      softWrap: true,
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
                          minWidth: sizes.minTapTargetHeight,
                          minHeight: sizes.minTapTargetHeight,
                        ),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Icon(Icons.close, size: sizes.titleIconSize),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: sizes.betweenSpacing),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
