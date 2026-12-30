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
import '../../core/design_system/design_system.dart';
import '../controls/created_by_checkbox.dart';
import '../controls/favorite_checkbox.dart';
import 'live_search_form_mixin.dart';

/// Shared multi-filter search form for exercises, workouts, and workout plans.
/// Replaces `BaseCommonSearchForm`.
class CommonEntitySearchForm extends StatefulWidget {
  final String nameLabel;
  final bool isLoading;
  final String initialName;
  final Difficulty? initialDifficulty;
  final MuscleGroup? initialMuscleGroup;
  final int? initialEquipmentId;
  final Map<int, String>? equipmentSelection;
  final bool initialIsFavorite;
  final CreatedBy? initialCreatedBy;
  final bool showMuscleGroup;
  final bool showCreatedBy;
  final bool collapsibleFilters;
  final void Function({
    required String name,
    required Difficulty? difficulty,
    required MuscleGroup? muscleGroup,
    required int? equipmentId,
    required bool isFavourite,
    required CreatedBy? createdBy,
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

  const CommonEntitySearchForm({
    super.key,
    required this.nameLabel,
    required this.isLoading,
    required this.initialName,
    required this.initialDifficulty,
    this.initialMuscleGroup,
    this.initialEquipmentId,
    this.equipmentSelection,
    required this.initialIsFavorite,
    this.initialCreatedBy,
    this.showMuscleGroup = true,
    this.showCreatedBy = false,
    this.collapsibleFilters = false,
    required this.onSubmit,
    this.onSharedFiltersChanged,
  });

  @override
  State<CommonEntitySearchForm> createState() => _CommonEntitySearchFormState();
}

class _CommonEntitySearchFormState extends State<CommonEntitySearchForm>
    with LiveSearchFormMixin<CommonEntitySearchForm> {
  Difficulty? _difficulty;
  MuscleGroup? _muscleGroup;
  int? _equipmentId;
  late bool _isFavourite;
  CreatedBy? _createdBy;

  String _signature({
    required String name,
    required Difficulty? difficulty,
    required MuscleGroup? muscleGroup,
    required int? equipmentId,
    required bool isFavourite,
    required CreatedBy? createdBy,
  }) =>
      '${name.trim()}|${difficulty?.name}|${widget.showMuscleGroup ? muscleGroup?.name : ''}|$equipmentId|$isFavourite|${createdBy?.name}';

  @override
  String searchSignature() => _signature(
    name: searchName,
    difficulty: _difficulty,
    muscleGroup: _muscleGroup,
    equipmentId: _equipmentId,
    isFavourite: _isFavourite,
    createdBy: _createdBy,
  );

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(
      name: searchName,
      difficulty: _difficulty,
      muscleGroup: widget.showMuscleGroup ? _muscleGroup : null,
      equipmentId: _equipmentId,
      isFavourite: _isFavourite,
      createdBy: _createdBy,
    );
  }

  @override
  void initState() {
    super.initState();
    _difficulty = widget.initialDifficulty;
    _muscleGroup = widget.showMuscleGroup ? widget.initialMuscleGroup : null;
    _equipmentId = widget.initialEquipmentId;
    _isFavourite = widget.initialIsFavorite;
    _createdBy = widget.initialCreatedBy;
    initLiveSearch(widget.initialName);
  }

  @override
  void didUpdateWidget(CommonEntitySearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    var changed = false;
    var muscleGroupModeChanged = false;
    if (oldWidget.showMuscleGroup && !widget.showMuscleGroup) {
      searchDebouncer.cancel();
      _muscleGroup = null;
      muscleGroupModeChanged = true;
    } else if (!oldWidget.showMuscleGroup && widget.showMuscleGroup) {
      searchDebouncer.cancel();
      _muscleGroup = widget.initialMuscleGroup;
      muscleGroupModeChanged = true;
    }

    final oldSignature = _signature(
      name: oldWidget.initialName,
      difficulty: oldWidget.initialDifficulty,
      muscleGroup: oldWidget.initialMuscleGroup,
      equipmentId: oldWidget.initialEquipmentId,
      isFavourite: oldWidget.initialIsFavorite,
      createdBy: oldWidget.initialCreatedBy,
    );
    final newSignature = _signature(
      name: widget.initialName,
      difficulty: widget.initialDifficulty,
      muscleGroup: widget.initialMuscleGroup,
      equipmentId: widget.initialEquipmentId,
      isFavourite: widget.initialIsFavorite,
      createdBy: widget.initialCreatedBy,
    );

    if (oldSignature != newSignature && !isEchoedSubmit(newSignature)) {
      if (syncSearchName(oldWidget.initialName, widget.initialName)) {
        changed = true;
      }
      if (oldWidget.initialDifficulty != widget.initialDifficulty &&
          widget.initialDifficulty != _difficulty) {
        _difficulty = widget.initialDifficulty;
        changed = true;
      }
      if (!muscleGroupModeChanged &&
          oldWidget.initialMuscleGroup != widget.initialMuscleGroup &&
          widget.initialMuscleGroup != _muscleGroup) {
        _muscleGroup = widget.initialMuscleGroup;
        changed = true;
      }
      if (oldWidget.initialEquipmentId != widget.initialEquipmentId &&
          widget.initialEquipmentId != _equipmentId) {
        _equipmentId = widget.initialEquipmentId;
        changed = true;
      }
      if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
          widget.initialIsFavorite != _isFavourite) {
        _isFavourite = widget.initialIsFavorite;
        changed = true;
      }
      if (oldWidget.initialCreatedBy != widget.initialCreatedBy &&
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

    if (muscleGroupModeChanged || changed) {
      resetSubmittedSignature(searchSignature());
    }
  }

  int get _activeFilterCount {
    var count = 0;
    if (_isFavourite) count++;
    if (widget.showCreatedBy && _createdBy != null) count++;
    if (_difficulty != null) count++;
    if (widget.showMuscleGroup && _muscleGroup != null) count++;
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

  Widget _buildFavoriteCheckbox() => FavoriteCheckbox(
    value: _isFavourite,
    onChanged: (value) => applyFilterChange(
      () => _isFavourite = value,
      afterSetState: _notifySharedFiltersChanged,
    ),
  );

  Widget _buildCreatedByCheckbox() => CreatedByCheckbox(
    value: _createdBy,
    onChanged: (value) => applyFilterChange(
      () => _createdBy = value,
      afterSetState: _notifySharedFiltersChanged,
    ),
  );

  Widget _buildDifficultyDropdown(AppSizes sizes) => AppDropdown<Difficulty>(
    isLoading: false,
    value: _difficulty,
    emptyLabel: 'All Difficulties',
    items: Difficulty.values,
    labelBuilder: EnumDisplayNames.getDifficultyDisplayName,
    onChanged: (value) => applyFilterChange(
      () => _difficulty = value,
      afterSetState: _notifySharedFiltersChanged,
    ),
    prefixIcon: Icon(Icons.bolt, size: sizes.bodyIconSize),
  );

  Widget _buildMuscleGroupDropdown(AppSizes sizes) => AppDropdown<MuscleGroup>(
    isLoading: false,
    value: _muscleGroup,
    emptyLabel: 'All Muscle Groups',
    items: MuscleGroup.values,
    labelBuilder: EnumDisplayNames.getMuscleGroupDisplayName,
    onChanged: (value) => applyFilterChange(() => _muscleGroup = value),
    prefixIcon: Icon(Icons.accessibility_new, size: sizes.bodyIconSize),
  );

  Widget _buildEquipmentDropdown(AppSizes sizes) => AppDropdown<int>(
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
    prefixIcon: Icon(Icons.build_outlined, size: sizes.bodyIconSize),
  );

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final searchField = buildLiveSearchField(
      hintText: 'Search ${widget.nameLabel}...',
      onNameChanged: (_) => _notifySharedFiltersChanged(),
    );

    if (widget.collapsibleFilters) {
      return Column(
        children: [
          searchField,
          SizedBox(height: sizes.halfSpacing),
          AppCollapsibleFilters(
            toggleKey: const ValueKey('common-search-filters-toggle'),
            initiallyExpanded: _activeFilterCount > 0,
            activeFilterCount: _activeFilterCount,
            onClearAll: () => applyFilterChange(() {
              _isFavourite = false;
              _createdBy = null;
              _difficulty = null;
              _muscleGroup = null;
              _equipmentId = null;
            }, afterSetState: _notifySharedFiltersChanged),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _buildFavoriteCheckbox(),
                    if (widget.showCreatedBy) ...[
                      SizedBox(width: sizes.halfSpacing),
                      _buildCreatedByCheckbox(),
                    ],
                    SizedBox(width: sizes.halfSpacing),
                    Expanded(child: _buildDifficultyDropdown(sizes)),
                  ],
                ),
                if (widget.showMuscleGroup ||
                    widget.equipmentSelection != null) ...[
                  SizedBox(height: sizes.halfSpacing),
                  Row(
                    children: [
                      if (widget.showMuscleGroup)
                        Expanded(child: _buildMuscleGroupDropdown(sizes)),
                      if (widget.showMuscleGroup &&
                          widget.equipmentSelection != null)
                        SizedBox(width: sizes.halfSpacing),
                      if (widget.equipmentSelection != null)
                        Expanded(child: _buildEquipmentDropdown(sizes)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        searchField,
        SizedBox(height: sizes.spacing),
        Row(
          children: [
            _buildFavoriteCheckbox(),
            if (widget.showCreatedBy) ...[
              SizedBox(width: sizes.halfSpacing),
              _buildCreatedByCheckbox(),
            ],
            SizedBox(width: sizes.halfSpacing),
            Expanded(child: _buildDifficultyDropdown(sizes)),
            if (widget.showMuscleGroup) ...[
              SizedBox(width: sizes.halfSpacing),
              Expanded(child: _buildMuscleGroupDropdown(sizes)),
            ],
          ],
        ),
        if (widget.equipmentSelection != null) ...[
          SizedBox(height: sizes.spacing),
          _buildEquipmentDropdown(sizes),
        ],
      ],
    );
  }
}
