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

/// Internal scroll-threshold pagination lifecycle shared by `AppPaginatedList`
/// and `AppPaginatedGrid`.
mixin PaginatedScrollMixin<W extends StatefulWidget> on State<W> {
  ScrollController? _internalController;
  ScrollController? _attachedController;

  ScrollController? get externalScrollController;
  bool get shouldAttachScrollController => true;
  bool get canLoadMore;
  double get loadMoreThreshold;
  VoidCallback? get onLoadMore;

  ScrollController get effectiveScrollController =>
      externalScrollController ?? (_internalController ??= ScrollController());

  void _syncScrollListener() {
    final target = shouldAttachScrollController
        ? effectiveScrollController
        : null;
    if (_attachedController == target) return;
    _attachedController?.removeListener(_handleScroll);
    _attachedController = target;
    _attachedController?.addListener(_handleScroll);
  }

  @override
  void initState() {
    super.initState();
    _syncScrollListener();
  }

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncScrollListener();
  }

  @override
  void dispose() {
    _attachedController?.removeListener(_handleScroll);
    _attachedController = null;
    _internalController?.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!canLoadMore || onLoadMore == null) {
      return;
    }
    final controller = _attachedController;
    if (controller == null || controller.positions.length != 1) {
      return;
    }
    final position = controller.position;
    if (position.pixels >= position.maxScrollExtent - loadMoreThreshold) {
      onLoadMore!();
    }
  }
}
