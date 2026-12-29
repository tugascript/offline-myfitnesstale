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

import 'record_history_sliver_shell.dart';

/// Attaches a listener to an optional external [ScrollController] and invokes
/// [onNearScrollBottom] whenever the viewport scrolls past the pagination
/// threshold.
mixin ScrollPaginationMixin<T extends StatefulWidget> on State<T> {
  ScrollController? get paginationScrollController;

  void onNearScrollBottom();

  void _handlePaginationScroll() {
    if (!isNearScrollBottom(paginationScrollController)) return;
    onNearScrollBottom();
  }

  /// Moves the scroll listener from [oldController] to
  /// [paginationScrollController] when the controller reference changes.
  void updatePaginationListener(ScrollController? oldController) {
    if (oldController != paginationScrollController) {
      oldController?.removeListener(_handlePaginationScroll);
      paginationScrollController?.addListener(_handlePaginationScroll);
    }
  }

  @override
  void initState() {
    super.initState();
    paginationScrollController?.addListener(_handlePaginationScroll);
  }

  @override
  void dispose() {
    paginationScrollController?.removeListener(_handlePaginationScroll);
    super.dispose();
  }
}
