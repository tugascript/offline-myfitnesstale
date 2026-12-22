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

class _SearchFavoriteFormState extends State<SearchFavoriteForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late String _name;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _isFavorite = widget.initialIsFavorite;
    _nameController.text = _name;
  }

  @override
  void didUpdateWidget(SearchFavoriteForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName &&
        widget.initialName != _name) {
      _name = widget.initialName;
      _nameController.text = widget.initialName;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _isFavorite) {
      _isFavorite = widget.initialIsFavorite;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    if (widget.isLoading) return;
    setState(() => _isFavorite = false);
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
                  isLoading: widget.isLoading,
                  controller: _nameController,
                  hintText: 'Search ${widget.nameLabel}...',
                  showClearButton: _name.isNotEmpty,
                  onClear: () {
                    setState(() => _name = '');
                    _nameController.clear();
                  },
                  onChanged: (value) {
                    final wasEmpty = _name.isEmpty;
                    _name = value;
                    if (wasEmpty != value.isEmpty) {
                      setState(() {});
                    }
                  },
                  onSaved: (value) {
                    if (value != null) _name = value;
                  },
                  onFieldSubmitted: (_) => _submit(),
                  prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              AppSearchButton(isLoading: widget.isLoading, onPressed: _submit),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppCollapsibleFilters(
            toggleKey: const ValueKey('search-favorite-filters-toggle'),
            initiallyExpanded: _isFavorite,
            activeFilterCount: _isFavorite ? 1 : 0,
            onClearAll: _clearFilters,
            child: Row(
              children: [
                FavoriteCheckbox(
                  value: _isFavorite,
                  tooltip: _isFavorite
                      ? 'Show all ${widget.nameLabel}'
                      : 'Filter favorite ${widget.nameLabel}',
                  onChanged: (value) => setState(() => _isFavorite = value),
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
    widget.onSubmit(name: _name, isFavorite: _isFavorite);
  }
}
