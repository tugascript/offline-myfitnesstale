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

import 'package:cupertino_ui/cupertino_ui.dart';

import '../../tokens/build_context_tokens.dart';

class AppNumberWheel extends StatelessWidget {
  final int minValue;
  final int maxValue;
  final double? itemExtent;
  final double? fontSize;
  final String Function(int value)? labelBuilder;
  final FixedExtentScrollController? scrollController;
  final ValueChanged<int>? onSelectedItemChanged;

  const AppNumberWheel({
    super.key,
    required this.minValue,
    required this.maxValue,
    this.itemExtent,
    this.fontSize,
    this.labelBuilder,
    this.scrollController,
    this.onSelectedItemChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final resolvedFontSize = fontSize ?? sizes.subtitleFontSize;
    final resolvedItemExtent = itemExtent ?? sizes.fontSize * 2.5;
    final count = maxValue - minValue + 1;

    return CupertinoPicker(
      scrollController: scrollController,
      itemExtent: resolvedItemExtent,
      onSelectedItemChanged: onSelectedItemChanged,
      children: List.generate(count, (index) {
        final value = minValue + index;
        return Center(
          child: Text(
            labelBuilder?.call(value) ?? '$value',
            style: TextStyle(
              fontSize: resolvedFontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }),
    );
  }
}
