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
import '../display/app_illustration.dart';
import '../surfaces/app_card.dart';

enum AppEmptyStateVariant { card, inline }

/// Unified empty state primitive replacing `EmptyCard`, `NotFoundList`, and
/// custom feature empty cards.
class AppEmptyState extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? illustration;
  final IconData? icon;
  final List<Widget> actions;
  final AppEmptyStateVariant variant;
  final double? height;

  /// Whether the inline variant wraps its content in a [SingleChildScrollView].
  ///
  /// Set to `false` only when mounted inside `SliverFillRemaining(hasScrollBody: false)`
  /// or another bounded parent that prevents overflow.
  final bool scrollable;

  const AppEmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.illustration,
    this.icon,
    this.actions = const [],
    this.variant = AppEmptyStateVariant.card,
    this.height,
    this.scrollable = true,
  });

  /// Compact inline empty state for lists (replaces `NotFoundList`).
  factory AppEmptyState.list({
    Key? key,
    String? entityName,
    String? message,
    String? subtitle,
    Widget? illustration,
    IconData? icon,
    double? height,
    bool scrollable = true,
    List<Widget> actions = const [],
  }) {
    final resolvedIllustration =
        illustration ??
        (icon == null
            ? const AppIllustration.compactEmptyState(
                assetPath: 'assets/svgs/empty_states/empty_search.svg',
              )
            : null);
    return AppEmptyState(
      key: key,
      title: message ?? 'No ${entityName ?? 'items'} found',
      subtitle: subtitle,
      illustration: resolvedIllustration,
      icon: resolvedIllustration == null ? icon : null,
      height: height,
      scrollable: scrollable,
      actions: actions,
      variant: AppEmptyStateVariant.inline,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isInline = variant == AppEmptyStateVariant.inline;

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (illustration != null)
          illustration!
        else if (icon != null)
          Icon(
            icon,
            size: sizes.iconXl,
            color: isInline ? colors.textSubtle : colors.textMuted,
          ),
        if (illustration != null || icon != null)
          SizedBox(height: sizes.spacing),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isInline ? sizes.subtitleFontSize : sizes.titleFontSize,
            fontWeight: isInline ? null : FontWeight.bold,
            color: isInline ? colors.textSubtle : null,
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

    if (!isInline) {
      return AppCard(
        fullWidth: true,
        padding: EdgeInsets.symmetric(
          horizontal: sizes.padding,
          vertical: sizes.doublePadding,
        ),
        child: content,
      );
    }

    final centered = Center(
      child: scrollable
          ? SingleChildScrollView(primary: false, child: content)
          : content,
    );
    if (height != null) {
      return SizedBox(height: height, child: centered);
    }

    return Padding(padding: EdgeInsets.all(sizes.padding), child: centered);
  }
}
