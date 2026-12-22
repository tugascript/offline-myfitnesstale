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

import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class EquipmentsSearchForm extends StatefulWidget {
  final bool isLoading;
  final String initialName;
  final EquipmentRarity? initialRarity;
  final bool initialIsFavorite;
  final CreatedBy? initialCreatedBy;
  final void Function({
    required String name,
    required EquipmentRarity? rarity,
    required bool isFavorite,
    required CreatedBy? createdBy,
  })
  onSubmit;

  const EquipmentsSearchForm({
    super.key,
    required this.initialName,
    this.initialRarity,
    required this.initialIsFavorite,
    this.initialCreatedBy,
    required this.isLoading,
    required this.onSubmit,
  });

  @override
  State<EquipmentsSearchForm> createState() => _EquipmentsSearchFormState();
}

class _EquipmentsSearchFormState extends State<EquipmentsSearchForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late final _FormData _data;

  int get _activeFilterCount =>
      (_data.isFavorite ? 1 : 0) +
      (_data.createdBy != null ? 1 : 0) +
      (_data.rarity != null ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      name: widget.initialName,
      rarity: widget.initialRarity,
      isFavorite: widget.initialIsFavorite,
      createdBy: widget.initialCreatedBy,
    );
    _nameController.text = _data.name;
  }

  @override
  void didUpdateWidget(EquipmentsSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName &&
        widget.initialName != _data.name) {
      _data.name = widget.initialName;
      _nameController.text = widget.initialName;
    }
    if (oldWidget.initialRarity != widget.initialRarity &&
        widget.initialRarity != _data.rarity) {
      _data.rarity = widget.initialRarity;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _data.isFavorite) {
      _data.isFavorite = widget.initialIsFavorite;
    }
    if (oldWidget.initialCreatedBy != widget.initialCreatedBy &&
        widget.initialCreatedBy != _data.createdBy) {
      _data.createdBy = widget.initialCreatedBy;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final iconSize = sizes.bodyIconSize;

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextFormField(
                  controller: _nameController,
                  hintText: 'Search Equipment...',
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
                      _data.name = value;
                    }
                  },
                  onFieldSubmitted: (_) => _submit(),
                  prefixIcon: Icon(Icons.search, size: iconSize),
                  isLoading: widget.isLoading,
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              AppSearchButton(isLoading: widget.isLoading, onPressed: _submit),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppCollapsibleFilters(
            toggleKey: const ValueKey('equipment-filters-toggle'),
            initiallyExpanded: _activeFilterCount > 0,
            activeFilterCount: _activeFilterCount,
            onClearAll: _clearSecondaryFilters,
            child: Row(
              children: [
                FavoriteCheckbox(
                  value: _data.isFavorite,
                  onChanged: (value) {
                    setState(() {
                      _data.isFavorite = value;
                    });
                  },
                ),
                SizedBox(width: sizes.halfSpacing),
                CreatedByCheckbox(
                  value: _data.createdBy,
                  onChanged: (value) {
                    setState(() {
                      _data.createdBy = value;
                    });
                  },
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: AppDropdown<EquipmentRarity>(
                    isLoading: widget.isLoading,
                    value: _data.rarity,
                    emptyLabel: 'All Rarities',
                    items: EquipmentRarity.values,
                    labelBuilder:
                        EnumDisplayNames.getEquipmentRarityDisplayName,
                    onChanged: (value) {
                      setState(() {
                        _data.rarity = value;
                      });
                    },
                    onSaved: (value) {
                      _data.rarity = value;
                    },
                    prefixIcon: Icon(Icons.diamond_outlined, size: iconSize),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _clearSecondaryFilters() {
    if (widget.isLoading) return;
    setState(() {
      _data.rarity = null;
      _data.isFavorite = false;
      _data.createdBy = null;
    });
    _submit();
  }

  void _submit() {
    if (widget.isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();
    widget.onSubmit(
      name: _data.name,
      rarity: _data.rarity,
      isFavorite: _data.isFavorite,
      createdBy: _data.createdBy,
    );
  }
}

final class _FormData {
  String name;
  EquipmentRarity? rarity;
  bool isFavorite;
  CreatedBy? createdBy;

  _FormData({
    required this.name,
    required this.rarity,
    required this.isFavorite,
    required this.createdBy,
  });
}
