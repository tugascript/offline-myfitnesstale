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
import '../surfaces/app_card.dart';

enum AppEmptyStateVariant { card, inline }

/// Unified empty state primitive replacing `EmptyCard`, `NotFoundList`, and
/// custom feature empty cards.
class AppEmptyState extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? emoji;
  final IconData? icon;
  final List<Widget> actions;
  final AppEmptyStateVariant variant;
  final double? height;

  const AppEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.emoji,
    this.icon,
    this.actions = const [],
    this.variant = AppEmptyStateVariant.card,
    this.height,
  });

  /// Compact inline empty state for lists (replaces `NotFoundList`).
  factory AppEmptyState.list({
    Key? key,
    String? entityName,
    String? message,
    IconData icon = Icons.search_off,
    double? height,
    List<Widget> actions = const [],
  }) {
    return AppEmptyState(
      key: key,
      title: message ?? 'No ${entityName ?? 'items'} found',
      icon: icon,
      height: height,
      actions: actions,
      variant: AppEmptyStateVariant.inline,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    if (variant == AppEmptyStateVariant.inline) {
      final content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (emoji != null)
            Text(emoji!, style: TextStyle(fontSize: sizes.doubleTitleFontSize))
          else if (icon != null)
            Icon(icon, size: sizes.iconXl, color: colors.textSubtle),
          SizedBox(height: sizes.spacing),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              color: colors.textSubtle,
            ),
          ),
          if (subtitle != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
          if (actions.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            ...actions,
          ],
        ],
      );

      final scrollableContent = SingleChildScrollView(child: content);
      if (height != null) {
        return SizedBox(
          height: height,
          child: Center(child: scrollableContent),
        );
      }

      return Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: Center(child: scrollableContent),
      );
    }

    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.padding,
        vertical: sizes.doublePadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (emoji != null)
            Text(
              emoji!,
              style: TextStyle(
                fontSize: sizes.doubleTitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            )
          else if (icon != null)
            Icon(icon, size: sizes.iconXl, color: colors.textMuted),
          SizedBox(height: sizes.spacing),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.titleFontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (subtitle != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
          if (actions.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            ...actions,
          ],
        ],
      ),
    );
  }
}
