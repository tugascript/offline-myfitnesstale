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

/// Returns `true` when [controller] is attached, scrollable, and scrolled to
/// at least [threshold] of its `maxScrollExtent`.
bool isNearScrollBottom(
  ScrollController? controller, {
  double threshold = 0.9,
}) {
  if (controller == null || !controller.hasClients) return false;
  final position = controller.position;
  return position.maxScrollExtent > 0 &&
      position.pixels >= position.maxScrollExtent * threshold;
}

/// Shared `SliverMainAxisGroup` wrapper combining a history [headerSliver]
/// with one or more state-resolved [bodySlivers] (error, loading skeleton,
/// empty state, chart, or paginated list + footer).
class RecordHistorySliverShell extends StatelessWidget {
  final Widget headerSliver;
  final List<Widget> bodySlivers;

  const RecordHistorySliverShell({
    super.key,
    required this.headerSliver,
    required this.bodySlivers,
  });

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(slivers: [headerSliver, ...bodySlivers]);
  }
}
