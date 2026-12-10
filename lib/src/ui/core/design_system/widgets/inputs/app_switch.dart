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

/// Square-cornered accessible toggle switch. Replaces `SharpSwitch`.
class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final double? thumbSize;
  final EdgeInsetsGeometry? padding;
  final String? semanticLabel;

  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.thumbSize,
    this.padding,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final switchTheme = theme.switchTheme;
    final resolvedThumb = thumbSize ?? sizes.switchThumbSize;
    final resolvedPadding = padding ?? EdgeInsets.all(sizes.eighthPadding);
    final isInteractive = enabled && onChanged != null;

    final activeColor =
        switchTheme.trackColor?.resolve({WidgetState.selected}) ??
        theme.colorScheme.primary;
    final inactiveColor =
        switchTheme.trackColor?.resolve({}) ?? theme.disabledColor;
    final thumbColor =
        switchTheme.thumbColor?.resolve(value ? {WidgetState.selected} : {}) ??
        (value ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface);

    final trackWidth = resolvedThumb * 2.0;
    final trackHeight = resolvedThumb;

    return Semantics(
      toggled: value,
      enabled: isInteractive,
      label: semanticLabel,
      child: InkWell(
        onTap: isInteractive ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: sizes.minTapTarget,
            minHeight: sizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Opacity(
              opacity: isInteractive ? 1.0 : 0.5,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: trackWidth + resolvedPadding.horizontal,
                height: trackHeight + resolvedPadding.vertical,
                padding: resolvedPadding,
                color: value ? activeColor : inactiveColor,
                child: Stack(
                  children: [
                    AnimatedAlign(
                      duration: const Duration(milliseconds: 200),
                      alignment: value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        width: resolvedThumb,
                        height: resolvedThumb,
                        color: thumbColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
