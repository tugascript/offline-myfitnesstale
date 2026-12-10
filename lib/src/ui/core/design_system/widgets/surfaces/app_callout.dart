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

enum AppCalloutTone { info, warning, danger, success, accent, neutral }

/// Sharp-cornered tinted & bordered callout container for inline notices,
/// highlighted rows, or actionable error banners.
class AppCallout extends StatelessWidget {
  final Widget? child;
  final String? message;
  final IconData? icon;
  final AppCalloutTone tone;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final Widget? action;
  final double backgroundAlpha;

  const AppCallout({
    super.key,
    this.child,
    this.message,
    this.icon,
    this.tone = AppCalloutTone.info,
    this.color,
    this.padding,
    this.action,
    this.backgroundAlpha = 0.14,
  }) : assert(
         child != null || message != null,
         'Either child or message must be provided',
       );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    final resolvedColor =
        color ??
        switch (tone) {
          AppCalloutTone.info => colors.info,
          AppCalloutTone.warning => colors.warning,
          AppCalloutTone.danger => colors.danger,
          AppCalloutTone.success => colors.success,
          AppCalloutTone.accent => colors.primaryEmphasis,
          AppCalloutTone.neutral => colors.border,
        };

    final body =
        child ??
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, color: resolvedColor, size: sizes.subtitleIconSize),
              SizedBox(width: sizes.halfSpacing),
            ],
            Expanded(
              child: Text(
                message!,
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  color: tone == AppCalloutTone.neutral
                      ? colors.textPrimary
                      : resolvedColor,
                ),
              ),
            ),
          ],
        );

    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(sizes.padding),
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: backgroundAlpha),
        border: Border.all(color: resolvedColor, width: 1),
      ),
      child: action != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                body,
                SizedBox(height: sizes.spacing),
                action!,
              ],
            )
          : body,
    );
  }
}
