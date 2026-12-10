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

/// Titled section container with optional leading icon, trailing action,
/// and card surface wrapper. Replaces `TitledSection`.
class AppSection extends StatelessWidget {
  final String title;
  final Widget child;
  final IconData? icon;
  final Widget? trailing;
  final bool wrapInCard;
  final EdgeInsetsGeometry? cardPadding;

  const AppSection({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
    this.wrapInCard = true,
    this.cardPadding,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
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
              ),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: sizes.spacing),
        if (wrapInCard)
          AppCard(padding: cardPadding, fullWidth: true, child: child)
        else
          child,
      ],
    );
  }
}
