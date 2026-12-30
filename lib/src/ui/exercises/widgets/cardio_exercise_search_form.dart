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

class CardioExerciseSearchForm extends StatefulWidget {
  final bool isLoading;
  final String? initialName;
  final Difficulty? initialDifficulty;
  final CardioBaseMode? initialCardioBaseMode;
  final CardioUnitType? initialCardioUnitType;
  final int? initialEquipmentId;
  final Map<int, String>? equipmentSelection;
  final bool initialIsFavorite;
  final CreatedBy? initialCreatedBy;
  final bool showCreatedBy;
  final void Function({
    String? name,
    Difficulty? difficulty,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    int? equipmentId,
    bool isFavourite,
    CreatedBy? createdBy,
  })
  onSubmit;
  final void Function({
    required String name,
    required Difficulty? difficulty,
    required int? equipmentId,
    required bool isFavourite,
    required CreatedBy? createdBy,
  })?
  onSharedFiltersChanged;

  const CardioExerciseSearchForm({
    super.key,
    required this.isLoading,
    this.initialName,
    this.initialDifficulty,
    this.initialCardioBaseMode,
    this.initialCardioUnitType,
    this.initialEquipmentId,
    this.equipmentSelection,
    this.initialIsFavorite = false,
    this.initialCreatedBy,
    this.showCreatedBy = true,
    required this.onSubmit,
    this.onSharedFiltersChanged,
  });

  @override
  State<CardioExerciseSearchForm> createState() =>
      _CardioExerciseSearchFormState();
}

class _CardioExerciseSearchFormState extends State<CardioExerciseSearchForm>
    with LiveSearchFormMixin<CardioExerciseSearchForm> {
  Difficulty? _difficulty;
  CardioBaseMode? _cardioBaseMode;
  CardioUnitType? _cardioUnitType;
  int? _equipmentId;
  late bool _isFavourite;
  CreatedBy? _createdBy;

  String _signature({
    required String name,
    required Difficulty? difficulty,
    required CardioBaseMode? cardioBaseMode,
    required CardioUnitType? cardioUnitType,
    required int? equipmentId,
    required bool isFavourite,
    required CreatedBy? createdBy,
  }) =>
      '${name.trim()}|${difficulty?.name}|${cardioBaseMode?.name}|${cardioUnitType?.name}|$equipmentId|$isFavourite|${createdBy?.name}';

  @override
  String searchSignature() => _signature(
    name: searchName,
    difficulty: _difficulty,
    cardioBaseMode: _cardioBaseMode,
    cardioUnitType: _cardioUnitType,
    equipmentId: _equipmentId,
    isFavourite: _isFavourite,
    createdBy: _createdBy,
  );

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(
      name: searchName,
      difficulty: _difficulty,
      cardioBaseMode: _cardioBaseMode,
      cardioUnitType: _cardioUnitType,
      equipmentId: _equipmentId,
      isFavourite: _isFavourite,
      createdBy: _createdBy,
    );
  }

  @override
  void initState() {
    super.initState();
    _difficulty = widget.initialDifficulty;
    _cardioBaseMode = widget.initialCardioBaseMode;
    _cardioUnitType = widget.initialCardioUnitType;
    _equipmentId = widget.initialEquipmentId;
    _isFavourite = widget.initialIsFavorite;
    _createdBy = widget.initialCreatedBy;
    initLiveSearch(widget.initialName ?? '');
  }

  @override
  void didUpdateWidget(covariant CardioExerciseSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSignature = _signature(
      name: oldWidget.initialName ?? '',
      difficulty: oldWidget.initialDifficulty,
      cardioBaseMode: oldWidget.initialCardioBaseMode,
      cardioUnitType: oldWidget.initialCardioUnitType,
      equipmentId: oldWidget.initialEquipmentId,
      isFavourite: oldWidget.initialIsFavorite,
      createdBy: oldWidget.initialCreatedBy,
    );
    final newSignature = _signature(
      name: widget.initialName ?? '',
      difficulty: widget.initialDifficulty,
      cardioBaseMode: widget.initialCardioBaseMode,
      cardioUnitType: widget.initialCardioUnitType,
      equipmentId: widget.initialEquipmentId,
      isFavourite: widget.initialIsFavorite,
      createdBy: widget.initialCreatedBy,
    );
    var changed = false;
    if (oldSignature != newSignature && !isEchoedSubmit(newSignature)) {
      changed = syncSearchName(
        oldWidget.initialName ?? '',
        widget.initialName ?? '',
      );
      if (widget.initialDifficulty != oldWidget.initialDifficulty &&
          widget.initialDifficulty != _difficulty) {
        _difficulty = widget.initialDifficulty;
        changed = true;
      }
      if (widget.initialCardioBaseMode != oldWidget.initialCardioBaseMode &&
          widget.initialCardioBaseMode != _cardioBaseMode) {
        _cardioBaseMode = widget.initialCardioBaseMode;
        changed = true;
      }
      if (widget.initialCardioUnitType != oldWidget.initialCardioUnitType &&
          widget.initialCardioUnitType != _cardioUnitType) {
        _cardioUnitType = widget.initialCardioUnitType;
        changed = true;
      }
      if (widget.initialEquipmentId != oldWidget.initialEquipmentId &&
          widget.initialEquipmentId != _equipmentId) {
        _equipmentId = widget.initialEquipmentId;
        changed = true;
      }
      if (widget.initialIsFavorite != oldWidget.initialIsFavorite &&
          widget.initialIsFavorite != _isFavourite) {
        _isFavourite = widget.initialIsFavorite;
        changed = true;
      }
      if (widget.initialCreatedBy != oldWidget.initialCreatedBy &&
          widget.initialCreatedBy != _createdBy) {
        _createdBy = widget.initialCreatedBy;
        changed = true;
      }
    }
    if (widget.equipmentSelection != null &&
        widget.equipmentSelection!.isNotEmpty &&
        _equipmentId != null &&
        !widget.equipmentSelection!.containsKey(_equipmentId)) {
      _equipmentId = null;
      changed = true;
    }
    if (changed) {
      resetSubmittedSignature(searchSignature());
    }
  }

  int get _activeFilterCount {
    var count = 0;
    if (_isFavourite) count++;
    if (widget.showCreatedBy && _createdBy != null) count++;
    if (_difficulty != null) count++;
    if (_cardioBaseMode != null) count++;
    if (_cardioUnitType != null) count++;
    if (widget.equipmentSelection != null && _equipmentId != null) count++;
    return count;
  }

  void _notifySharedFiltersChanged() {
    widget.onSharedFiltersChanged?.call(
      name: searchName,
      difficulty: _difficulty,
      equipmentId: _equipmentId,
      isFavourite: _isFavourite,
      createdBy: _createdBy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final double iconSize = sizes.bodyIconSize;
    final double spacing = sizes.halfSpacing;

    return Column(
      children: [
        buildLiveSearchField(
          hintText: 'Search Exercise...',
          onNameChanged: (_) => _notifySharedFiltersChanged(),
        ),
        SizedBox(height: spacing),
        AppCollapsibleFilters(
          toggleKey: const ValueKey('cardio-search-filters-toggle'),
          initiallyExpanded: _activeFilterCount > 0,
          activeFilterCount: _activeFilterCount,
          onClearAll: () => applyFilterChange(() {
            _isFavourite = false;
            _createdBy = null;
            _difficulty = null;
            _cardioBaseMode = null;
            _cardioUnitType = null;
            _equipmentId = null;
          }, afterSetState: _notifySharedFiltersChanged),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  FavoriteCheckbox(
                    value: _isFavourite,
                    onChanged: (value) => applyFilterChange(
                      () => _isFavourite = value,
                      afterSetState: _notifySharedFiltersChanged,
                    ),
                  ),
                  if (widget.showCreatedBy) ...[
                    SizedBox(width: spacing),
                    CreatedByCheckbox(
                      value: _createdBy,
                      onChanged: (value) => applyFilterChange(
                        () => _createdBy = value,
                        afterSetState: _notifySharedFiltersChanged,
                      ),
                    ),
                  ],
                  SizedBox(width: spacing),
                  Expanded(
                    child: AppDropdown<Difficulty>(
                      isLoading: false,
                      value: _difficulty,
                      emptyLabel: 'All Difficulties',
                      items: Difficulty.values,
                      labelBuilder: EnumDisplayNames.getDifficultyDisplayName,
                      onChanged: (value) => applyFilterChange(
                        () => _difficulty = value,
                        afterSetState: _notifySharedFiltersChanged,
                      ),
                      prefixIcon: Icon(Icons.bolt, size: iconSize),
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing),
              Row(
                children: [
                  Expanded(
                    child: AppDropdown<CardioBaseMode>(
                      key: const ValueKey('cardio-search-mode-dropdown'),
                      isLoading: false,
                      value: _cardioBaseMode,
                      emptyLabel: 'All Modes',
                      items: CardioBaseMode.values,
                      labelBuilder:
                          EnumDisplayNames.getCardioBaseModeDisplayName,
                      onChanged: (value) =>
                          applyFilterChange(() => _cardioBaseMode = value),
                      prefixIcon: Icon(Icons.timer_outlined, size: iconSize),
                    ),
                  ),
                  SizedBox(width: spacing),
                  Expanded(
                    child: AppDropdown<CardioUnitType>(
                      key: const ValueKey('cardio-search-unit-type-dropdown'),
                      isLoading: false,
                      value: _cardioUnitType,
                      emptyLabel: 'All Unit Types',
                      items: CardioUnitType.values,
                      labelBuilder:
                          EnumDisplayNames.getCardioUnitTypeDisplayName,
                      onChanged: (value) =>
                          applyFilterChange(() => _cardioUnitType = value),
                      prefixIcon: Icon(Icons.straighten, size: iconSize),
                    ),
                  ),
                ],
              ),
              if (widget.equipmentSelection != null) ...[
                SizedBox(height: spacing),
                AppDropdown<int>(
                  isLoading: false,
                  value: widget.equipmentSelection!.containsKey(_equipmentId)
                      ? _equipmentId
                      : null,
                  emptyLabel: 'All Equipment',
                  items: widget.equipmentSelection!.keys.toList(),
                  labelBuilder: (id) => widget.equipmentSelection![id]!,
                  onChanged: (value) => applyFilterChange(
                    () => _equipmentId = value,
                    afterSetState: _notifySharedFiltersChanged,
                  ),
                  prefixIcon: Icon(Icons.fitness_center, size: iconSize),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
