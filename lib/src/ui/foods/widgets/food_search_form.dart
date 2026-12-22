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

class _FoodSearchFormState extends State<FoodSearchForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late final _FormData _data;

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      name: widget.initialName,
      category: widget.initialCategory,
      isFavorite: widget.initialIsFavorite,
    );
    _nameController.text = widget.initialName;
  }

  @override
  void didUpdateWidget(FoodSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName &&
        widget.initialName != _data.name) {
      _data.name = widget.initialName;
      _nameController.text = widget.initialName;
    }
    if (oldWidget.initialCategory != widget.initialCategory &&
        widget.initialCategory != _data.category) {
      _data.category = widget.initialCategory;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _data.isFavorite) {
      _data.isFavorite = widget.initialIsFavorite;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  int get _activeFilterCount =>
      (_data.isFavorite ? 1 : 0) + (_data.category != null ? 1 : 0);

  void _clearSecondaryFilters() {
    if (widget.isLoading) return;
    setState(() {
      _data.category = null;
      _data.isFavorite = false;
    });
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextFormField(
                  key: const ValueKey('foods-search-input'),
                  isLoading: widget.isLoading,
                  controller: _nameController,
                  hintText: 'Search ${widget.nameLabel}...',
                  showClearButton: _data.name.isNotEmpty,
                  onClear: () {
                    setState(() {
                      _data.name = '';
                    });
                    _nameController.clear();
                  },
                  onChanged: (value) {
                    setState(() {
                      _data.name = value;
                    });
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.name = value;
                      });
                    }
                  },
                  onFieldSubmitted: (_) => _submit(),
                  prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              AppSearchButton(
                key: const ValueKey('foods-search-button'),
                isLoading: widget.isLoading,
                onPressed: _submit,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppCollapsibleFilters(
            toggleKey: const ValueKey('foods-filters-toggle'),
            initiallyExpanded: _activeFilterCount > 0,
            activeFilterCount: _activeFilterCount,
            onClearAll: _clearSecondaryFilters,
            child: Row(
              children: [
                FavoriteCheckbox(
                  key: const ValueKey('foods-filter-favorites'),
                  value: _data.isFavorite,
                  tooltip: _data.isFavorite
                      ? 'Show all ${widget.nameLabel}'
                      : 'Filter favorite ${widget.nameLabel}',
                  onChanged: (value) {
                    setState(() {
                      _data.isFavorite = value;
                    });
                  },
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: AppDropdown<FoodCategory>(
                    key: const ValueKey('foods-filter-category'),
                    isLoading: widget.isLoading,
                    value: _data.category,
                    emptyLabel: 'All Categories',
                    items: FoodCategory.values,
                    labelBuilder: EnumDisplayNames.getFoodCategoryDisplayName,
                    onChanged: (value) {
                      setState(() {
                        _data.category = value;
                      });
                    },
                    onSaved: (value) {
                      setState(() {
                        _data.category = value;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _submit() {
    if (widget.isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();
    widget.onSubmit(
      name: _data.name,
      category: _data.category,
      isFavorite: _data.isFavorite,
    );
  }
}

final class _FormData {
  String name;
  FoodCategory? category;
  bool isFavorite;

  _FormData({
    required this.name,
    required this.category,
    required this.isFavorite,
  });
}
