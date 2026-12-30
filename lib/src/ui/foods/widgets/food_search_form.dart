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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';

class FoodSearchForm extends StatefulWidget {
  final String nameLabel;
  final bool isLoading;
  final String initialName;
  final FoodCategory? initialCategory;
  final bool initialIsFavorite;
  final void Function({
    required String name,
    required FoodCategory? category,
    required bool isFavorite,
  })
  onSubmit;

  const FoodSearchForm({
    super.key,
    this.nameLabel = 'foods',
    required this.isLoading,
    required this.initialName,
    required this.initialCategory,
    required this.initialIsFavorite,
    required this.onSubmit,
  });

  @override
  State<FoodSearchForm> createState() => _FoodSearchFormState();
}

class _FoodSearchFormState extends State<FoodSearchForm>
    with LiveSearchFormMixin<FoodSearchForm> {
  FoodCategory? _category;
  late bool _isFavorite;

  String _signature({
    required String name,
    required FoodCategory? category,
    required bool isFavorite,
  }) => '${name.trim()}|${category?.name}|$isFavorite';

  @override
  String searchSignature() => _signature(
    name: searchName,
    category: _category,
    isFavorite: _isFavorite,
  );

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(
      name: searchName,
      category: _category,
      isFavorite: _isFavorite,
    );
  }

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _isFavorite = widget.initialIsFavorite;
    initLiveSearch(widget.initialName);
  }

  @override
  void didUpdateWidget(FoodSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSignature = _signature(
      name: oldWidget.initialName,
      category: oldWidget.initialCategory,
      isFavorite: oldWidget.initialIsFavorite,
    );
    final newSignature = _signature(
      name: widget.initialName,
      category: widget.initialCategory,
      isFavorite: widget.initialIsFavorite,
    );
    if (oldSignature == newSignature || isEchoedSubmit(newSignature)) {
      return;
    }
    var changed = syncSearchName(oldWidget.initialName, widget.initialName);
    if (oldWidget.initialCategory != widget.initialCategory &&
        widget.initialCategory != _category) {
      _category = widget.initialCategory;
      changed = true;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _isFavorite) {
      _isFavorite = widget.initialIsFavorite;
      changed = true;
    }
    if (changed) {
      resetSubmittedSignature(searchSignature());
    }
  }

  int get _activeFilterCount =>
      (_isFavorite ? 1 : 0) + (_category != null ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      children: [
        buildLiveSearchField(
          inputKey: const ValueKey('foods-search-input'),
          hintText: 'Search ${widget.nameLabel}...',
        ),
        SizedBox(height: sizes.halfSpacing),
        AppCollapsibleFilters(
          toggleKey: const ValueKey('foods-filters-toggle'),
          initiallyExpanded: _activeFilterCount > 0,
          activeFilterCount: _activeFilterCount,
          onClearAll: () => applyFilterChange(() {
            _category = null;
            _isFavorite = false;
          }),
          child: Row(
            children: [
              FavoriteCheckbox(
                key: const ValueKey('foods-filter-favorites'),
                value: _isFavorite,
                tooltip: _isFavorite
                    ? 'Show all ${widget.nameLabel}'
                    : 'Filter favorite ${widget.nameLabel}',
                onChanged: (value) =>
                    applyFilterChange(() => _isFavorite = value),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: AppDropdown<FoodCategory>(
                  key: const ValueKey('foods-filter-category'),
                  isLoading: false,
                  value: _category,
                  emptyLabel: 'All Categories',
                  items: FoodCategory.values,
                  labelBuilder: EnumDisplayNames.getFoodCategoryDisplayName,
                  onChanged: (value) =>
                      applyFilterChange(() => _category = value),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
