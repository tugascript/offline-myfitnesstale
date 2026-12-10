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

/// Square-cornered search icon button that shows an inline loading spinner
/// while a search request is in flight. Replaces `SearchFormButton` and
/// `_SmallSearchButton`.
class AppSearchButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool compact;

  const AppSearchButton({
    super.key,
    required this.isLoading,
    required this.onPressed,
    this.tooltip = 'Search',
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final indicatorSize = compact ? sizes.fontSize : sizes.iconMd;

    return IconButton(
      tooltip: tooltip,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      onPressed: isLoading ? null : onPressed,
      icon: isLoading
          ? SizedBox(
              width: indicatorSize,
              height: indicatorSize,
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              Icons.search,
              size: compact ? sizes.iconSm : sizes.iconMd,
              color: onPressed == null
                  ? colors.disabled
                  : theme.colorScheme.primary,
            ),
    );
  }
}
