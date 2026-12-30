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

class _EquipmentsSearchFormState extends State<EquipmentsSearchForm>
    with LiveSearchFormMixin<EquipmentsSearchForm> {
  EquipmentRarity? _rarity;
  late bool _isFavorite;
  CreatedBy? _createdBy;

  String _signature({
    required String name,
    required EquipmentRarity? rarity,
    required bool isFavorite,
    required CreatedBy? createdBy,
  }) => '${name.trim()}|${rarity?.name}|$isFavorite|${createdBy?.name}';

  @override
  String searchSignature() => _signature(
    name: searchName,
    rarity: _rarity,
    isFavorite: _isFavorite,
    createdBy: _createdBy,
  );

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(
      name: searchName,
      rarity: _rarity,
      isFavorite: _isFavorite,
      createdBy: _createdBy,
    );
  }

  int get _activeFilterCount =>
      (_isFavorite ? 1 : 0) +
      (_createdBy != null ? 1 : 0) +
      (_rarity != null ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _rarity = widget.initialRarity;
    _isFavorite = widget.initialIsFavorite;
    _createdBy = widget.initialCreatedBy;
    initLiveSearch(widget.initialName);
  }

  @override
  void didUpdateWidget(EquipmentsSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSignature = _signature(
      name: oldWidget.initialName,
      rarity: oldWidget.initialRarity,
      isFavorite: oldWidget.initialIsFavorite,
      createdBy: oldWidget.initialCreatedBy,
    );
    final newSignature = _signature(
      name: widget.initialName,
      rarity: widget.initialRarity,
      isFavorite: widget.initialIsFavorite,
      createdBy: widget.initialCreatedBy,
    );
    if (oldSignature == newSignature || isEchoedSubmit(newSignature)) {
      return;
    }
    var changed = syncSearchName(oldWidget.initialName, widget.initialName);
    if (oldWidget.initialRarity != widget.initialRarity &&
        widget.initialRarity != _rarity) {
      _rarity = widget.initialRarity;
      changed = true;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _isFavorite) {
      _isFavorite = widget.initialIsFavorite;
      changed = true;
    }
    if (oldWidget.initialCreatedBy != widget.initialCreatedBy &&
        widget.initialCreatedBy != _createdBy) {
      _createdBy = widget.initialCreatedBy;
      changed = true;
    }
    if (changed) {
      resetSubmittedSignature(searchSignature());
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final iconSize = sizes.bodyIconSize;

    return Column(
      children: [
        buildLiveSearchField(hintText: 'Search Equipment...'),
        SizedBox(height: sizes.halfSpacing),
        AppCollapsibleFilters(
          toggleKey: const ValueKey('equipment-filters-toggle'),
          initiallyExpanded: _activeFilterCount > 0,
          activeFilterCount: _activeFilterCount,
          onClearAll: () => applyFilterChange(() {
            _rarity = null;
            _isFavorite = false;
            _createdBy = null;
          }),
          child: Row(
            children: [
              FavoriteCheckbox(
                value: _isFavorite,
                onChanged: (value) =>
                    applyFilterChange(() => _isFavorite = value),
              ),
              SizedBox(width: sizes.halfSpacing),
              CreatedByCheckbox(
                value: _createdBy,
                onChanged: (value) =>
                    applyFilterChange(() => _createdBy = value),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: AppDropdown<EquipmentRarity>(
                  isLoading: false,
                  value: _rarity,
                  emptyLabel: 'All Rarities',
                  items: EquipmentRarity.values,
                  labelBuilder: EnumDisplayNames.getEquipmentRarityDisplayName,
                  onChanged: (value) =>
                      applyFilterChange(() => _rarity = value),
                  prefixIcon: Icon(Icons.diamond_outlined, size: iconSize),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
