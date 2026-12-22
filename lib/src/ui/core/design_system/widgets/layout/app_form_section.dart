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
import 'app_form_section_header.dart';

/// Editorial form section with a bold Title Case header, optional bare
/// monochrome leading [icon], optional subtitle and trailing metadata, and an
/// optional flat borderless square [AppCard] wrapper (inheriting theme card
/// elevation).
class AppFormSection extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final bool wrapInCard;
  final EdgeInsetsGeometry? cardPadding;
  final Color? borderColor;

  const AppFormSection({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.trailing,
    required this.child,
    this.wrapInCard = true,
    this.cardPadding,
    this.borderColor,
  }) : assert(
         wrapInCard || borderColor == null,
         'borderColor is only supported when wrapInCard is true',
       );

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFormSectionHeader(title: title, icon: icon, trailing: trailing),
        if (subtitle != null) ...[
          SizedBox(height: sizes.quarterSpacing),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
        ],
        SizedBox(height: sizes.halfSpacing),
        if (wrapInCard)
          AppCard(
            fullWidth: true,
            borderColor: borderColor,
            padding: cardPadding,
            child: child,
          )
        else
          child,
      ],
    );
  }
}
