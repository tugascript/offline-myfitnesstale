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
import '../buttons/app_text_button.dart';
import '../display/app_badge.dart';

/// Compact square toggleable container for secondary search filters.
///
/// Keeps primary search inputs visible while collapsing dense filter dropdowns
/// and checkboxes behind a `"Filters (N)"` bar on narrow screens and large text
/// scales.
class AppCollapsibleFilters extends StatefulWidget {
  final int activeFilterCount;
  final bool initiallyExpanded;
  final VoidCallback? onClearAll;
  final String label;
  final Key? toggleKey;
  final Widget child;

  const AppCollapsibleFilters({
    super.key,
    required this.activeFilterCount,
    this.initiallyExpanded = false,
    this.onClearAll,
    this.label = 'Filters',
    this.toggleKey,
    required this.child,
  });

  @override
  State<AppCollapsibleFilters> createState() => _AppCollapsibleFiltersState();
}

class _AppCollapsibleFiltersState extends State<AppCollapsibleFilters> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final hasActive = widget.activeFilterCount > 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          label: hasActive
              ? '${widget.label}, ${widget.activeFilterCount} active'
              : widget.label,
          child: Material(
            color: colors.surface,
            shape: BeveledRectangleBorder(
              side: BorderSide(
                color: hasActive ? colors.primaryEmphasis : colors.borderSubtle,
              ),
            ),
            child: InkWell(
              key: widget.toggleKey,
              borderRadius: BorderRadius.zero,
              onTap: () => setState(() => _expanded = !_expanded),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: sizes.minTapTarget),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: sizes.padding,
                    vertical: sizes.quarterPadding,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tune,
                        size: sizes.iconSm,
                        color: hasActive
                            ? colors.primaryEmphasis
                            : colors.textMuted,
                      ),
                      SizedBox(width: sizes.halfSpacing),
                      Expanded(
                        child: Wrap(
                          spacing: sizes.halfSpacing,
                          runSpacing: sizes.quarterSpacing,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              widget.label,
                              style: TextStyle(
                                fontSize: sizes.fontSize,
                                fontWeight: FontWeight.w600,
                                color: hasActive
                                    ? colors.primaryEmphasis
                                    : colors.textPrimary,
                              ),
                            ),
                            if (hasActive)
                              AppBadge(
                                label: '${widget.activeFilterCount}',
                                color: colors.primary,
                                isCompact: true,
                                fontWeight: FontWeight.bold,
                              ),
                          ],
                        ),
                      ),
                      if (hasActive && widget.onClearAll != null) ...[
                        AppTextButton(
                          label: 'Clear',
                          isDense: true,
                          uppercase: false,
                          onPressed: widget.onClearAll,
                        ),
                        SizedBox(width: sizes.quarterSpacing),
                      ],
                      Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: sizes.iconSm,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_expanded) ...[SizedBox(height: sizes.halfSpacing), widget.child],
      ],
    );
  }
}
