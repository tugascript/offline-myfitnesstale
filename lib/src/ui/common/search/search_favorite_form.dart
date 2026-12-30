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

import '../../core/design_system/design_system.dart';
import '../controls/favorite_checkbox.dart';
import 'live_search_form_mixin.dart';

class SearchFavoriteForm extends StatefulWidget {
  final String nameLabel;
  final bool isLoading;
  final String initialName;
  final bool initialIsFavorite;
  final void Function({required String name, required bool isFavorite})
  onSubmit;

  const SearchFavoriteForm({
    super.key,
    required this.nameLabel,
    required this.isLoading,
    required this.initialName,
    required this.initialIsFavorite,
    required this.onSubmit,
  });

  @override
  State<SearchFavoriteForm> createState() => _SearchFavoriteFormState();
}

class _SearchFavoriteFormState extends State<SearchFavoriteForm>
    with LiveSearchFormMixin<SearchFavoriteForm> {
  late bool _isFavorite;

  String _signature({required String name, required bool isFavorite}) =>
      '${name.trim()}|$isFavorite';

  @override
  String searchSignature() =>
      _signature(name: searchName, isFavorite: _isFavorite);

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(name: searchName, isFavorite: _isFavorite);
  }

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.initialIsFavorite;
    initLiveSearch(widget.initialName);
  }

  @override
  void didUpdateWidget(SearchFavoriteForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSignature = _signature(
      name: oldWidget.initialName,
      isFavorite: oldWidget.initialIsFavorite,
    );
    final newSignature = _signature(
      name: widget.initialName,
      isFavorite: widget.initialIsFavorite,
    );
    if (oldSignature == newSignature || isEchoedSubmit(newSignature)) {
      return;
    }
    var changed = syncSearchName(oldWidget.initialName, widget.initialName);
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _isFavorite) {
      _isFavorite = widget.initialIsFavorite;
      changed = true;
    }
    if (changed) {
      resetSubmittedSignature(searchSignature());
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      children: [
        buildLiveSearchField(hintText: 'Search ${widget.nameLabel}...'),
        SizedBox(height: sizes.halfSpacing),
        AppCollapsibleFilters(
          toggleKey: const ValueKey('search-favorite-filters-toggle'),
          initiallyExpanded: _isFavorite,
          activeFilterCount: _isFavorite ? 1 : 0,
          onClearAll: () => applyFilterChange(() => _isFavorite = false),
          child: Row(
            children: [
              FavoriteCheckbox(
                value: _isFavorite,
                tooltip: _isFavorite
                    ? 'Show all ${widget.nameLabel}'
                    : 'Filter favorite ${widget.nameLabel}',
                onChanged: (value) =>
                    applyFilterChange(() => _isFavorite = value),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
