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

class _CommonEntitySearchFormState extends State<CommonEntitySearchForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late String _name;
  Difficulty? _difficulty;
  MuscleGroup? _muscleGroup;
  int? _equipmentId;
  late bool _isFavourite;
  CreatedBy? _createdBy;

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _difficulty = widget.initialDifficulty;
    _muscleGroup = widget.initialMuscleGroup;
    _equipmentId = widget.initialEquipmentId;
    _isFavourite = widget.initialIsFavorite;
    _createdBy = widget.initialCreatedBy;
    _nameController.text = _name;
  }

  @override
  void didUpdateWidget(CommonEntitySearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialName != widget.initialName &&
        widget.initialName != _name) {
      _name = widget.initialName;
      _nameController.text = widget.initialName;
    }
    if (oldWidget.initialDifficulty != widget.initialDifficulty &&
        widget.initialDifficulty != _difficulty) {
      _difficulty = widget.initialDifficulty;
    }
    if (oldWidget.initialMuscleGroup != widget.initialMuscleGroup &&
        widget.initialMuscleGroup != _muscleGroup) {
      _muscleGroup = widget.initialMuscleGroup;
    }
    if (oldWidget.initialEquipmentId != widget.initialEquipmentId &&
        widget.initialEquipmentId != _equipmentId) {
      _equipmentId = widget.initialEquipmentId;
    }
    if (oldWidget.initialIsFavorite != widget.initialIsFavorite &&
        widget.initialIsFavorite != _isFavourite) {
      _isFavourite = widget.initialIsFavorite;
    }
    if (oldWidget.initialCreatedBy != widget.initialCreatedBy &&
        widget.initialCreatedBy != _createdBy) {
      _createdBy = widget.initialCreatedBy;
    }
    if (widget.equipmentSelection != null &&
        _equipmentId != null &&
        !widget.equipmentSelection!.containsKey(_equipmentId)) {
      _equipmentId = null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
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

  void _clearFilters() {
    setState(() {
      _isFavourite = false;
      _createdBy = null;
      _difficulty = null;
      _muscleGroup = null;
      _equipmentId = null;
    });
    _notifySharedFiltersChanged();
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final searchField = AppTextFormField(
      isLoading: widget.isLoading,
      controller: _nameController,
      hintText: 'Search ${widget.nameLabel}...',
      showClearButton: _name.isNotEmpty,
      onClear: () {
        setState(() => _name = '');
        _nameController.clear();
        _notifySharedFiltersChanged();
      },
      onChanged: (value) {
        final wasEmpty = _name.isEmpty;
        _name = value;
        if (wasEmpty != value.isEmpty) {
          setState(() {});
        }
        _notifySharedFiltersChanged();
      },
      onSaved: (value) {
        if (value != null) {
          _name = value;
        }
      },
      onFieldSubmitted: (_) => _submit(),
      prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
    );

    if (widget.collapsibleFilters) {
      return Form(
        key: _formKey,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: searchField),
                SizedBox(width: sizes.halfSpacing),
                AppSearchButton(
                  isLoading: widget.isLoading,
                  onPressed: _submit,
                ),
              ],
            ),
            SizedBox(height: sizes.halfSpacing),
            AppCollapsibleFilters(
              toggleKey: const ValueKey('common-search-filters-toggle'),
              initiallyExpanded: _activeFilterCount > 0,
              activeFilterCount: _activeFilterCount,
              onClearAll: _clearFilters,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      FavoriteCheckbox(
                        value: _isFavourite,
                        onChanged: (value) {
                          setState(() => _isFavourite = value);
                          _notifySharedFiltersChanged();
                        },
                      ),
                      if (widget.showCreatedBy) ...[
                        SizedBox(width: sizes.halfSpacing),
                        CreatedByCheckbox(
                          value: _createdBy,
                          onChanged: (value) {
                            setState(() => _createdBy = value);
                            _notifySharedFiltersChanged();
                          },
                        ),
                      ],
                      SizedBox(width: sizes.halfSpacing),
                      Expanded(
                        child: AppDropdown<Difficulty>(
                          isLoading: widget.isLoading,
                          value: _difficulty,
                          emptyLabel: 'All Difficulties',
                          items: Difficulty.values,
                          labelBuilder:
                              EnumDisplayNames.getDifficultyDisplayName,
                          onChanged: (value) {
                            setState(() => _difficulty = value);
                            _notifySharedFiltersChanged();
                          },
                          onSaved: (value) => _difficulty = value,
                          prefixIcon: Icon(
                            Icons.bolt,
                            size: sizes.bodyIconSize,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.showMuscleGroup ||
                      widget.equipmentSelection != null) ...[
                    SizedBox(height: sizes.halfSpacing),
                    Row(
                      children: [
                        if (widget.showMuscleGroup)
                          Expanded(
                            child: AppDropdown<MuscleGroup>(
                              isLoading: widget.isLoading,
                              value: _muscleGroup,
                              emptyLabel: 'All Muscle Groups',
                              items: MuscleGroup.values,
                              labelBuilder:
                                  EnumDisplayNames.getMuscleGroupDisplayName,
                              onChanged: (value) =>
                                  setState(() => _muscleGroup = value),
                              onSaved: (value) => _muscleGroup = value,
                              prefixIcon: Icon(
                                Icons.accessibility_new,
                                size: sizes.bodyIconSize,
                              ),
                            ),
                          ),
                        if (widget.showMuscleGroup &&
                            widget.equipmentSelection != null)
                          SizedBox(width: sizes.halfSpacing),
                        if (widget.equipmentSelection != null)
                          Expanded(
                            child: AppDropdown<int>(
                              isLoading: widget.isLoading,
                              value:
                                  widget.equipmentSelection!.containsKey(
                                    _equipmentId,
                                  )
                                  ? _equipmentId
                                  : null,
                              emptyLabel: 'All Equipment',
                              items: widget.equipmentSelection!.keys.toList(),
                              labelBuilder: (id) =>
                                  widget.equipmentSelection![id]!,
                              onChanged: (value) {
                                setState(() => _equipmentId = value);
                                _notifySharedFiltersChanged();
                              },
                              onSaved: (value) => _equipmentId = value,
                              prefixIcon: Icon(
                                Icons.build_outlined,
                                size: sizes.bodyIconSize,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        children: [
          searchField,
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              FavoriteCheckbox(
                value: _isFavourite,
                onChanged: (value) {
                  setState(() => _isFavourite = value);
                  _notifySharedFiltersChanged();
                },
              ),
              if (widget.showCreatedBy) ...[
                SizedBox(width: sizes.halfSpacing),
                CreatedByCheckbox(
                  value: _createdBy,
                  onChanged: (value) {
                    setState(() => _createdBy = value);
                    _notifySharedFiltersChanged();
                  },
                ),
              ],
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: AppDropdown<Difficulty>(
                  isLoading: widget.isLoading,
                  value: _difficulty,
                  emptyLabel: 'All Difficulties',
                  items: Difficulty.values,
                  labelBuilder: EnumDisplayNames.getDifficultyDisplayName,
                  onChanged: (value) {
                    setState(() => _difficulty = value);
                    _notifySharedFiltersChanged();
                  },
                  onSaved: (value) => _difficulty = value,
                  prefixIcon: Icon(Icons.bolt, size: sizes.bodyIconSize),
                ),
              ),
              if (widget.showMuscleGroup) ...[
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: AppDropdown<MuscleGroup>(
                    isLoading: widget.isLoading,
                    value: _muscleGroup,
                    emptyLabel: 'All Muscle Groups',
                    items: MuscleGroup.values,
                    labelBuilder: EnumDisplayNames.getMuscleGroupDisplayName,
                    onChanged: (value) => setState(() => _muscleGroup = value),
                    onSaved: (value) => _muscleGroup = value,
                    prefixIcon: Icon(
                      Icons.accessibility_new,
                      size: sizes.bodyIconSize,
                    ),
                  ),
                ),
              ],
              if (widget.equipmentSelection == null) ...[
                SizedBox(width: sizes.halfSpacing),
                AppSearchButton(
                  isLoading: widget.isLoading,
                  onPressed: _submit,
                ),
              ],
            ],
          ),
          if (widget.equipmentSelection != null) ...[
            SizedBox(height: sizes.spacing),
            Row(
              children: [
                Expanded(
                  child: AppDropdown<int>(
                    isLoading: widget.isLoading,
                    value: widget.equipmentSelection!.containsKey(_equipmentId)
                        ? _equipmentId
                        : null,
                    emptyLabel: 'All Equipment',
                    items: widget.equipmentSelection!.keys.toList(),
                    labelBuilder: (id) => widget.equipmentSelection![id]!,
                    onChanged: (value) {
                      setState(() => _equipmentId = value);
                      _notifySharedFiltersChanged();
                    },
                    onSaved: (value) => _equipmentId = value,
                    prefixIcon: Icon(
                      Icons.build_outlined,
                      size: sizes.bodyIconSize,
                    ),
                  ),
                ),
                SizedBox(width: sizes.halfSpacing),
                AppSearchButton(
                  isLoading: widget.isLoading,
                  onPressed: _submit,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _notifySharedFiltersChanged() {
    widget.onSharedFiltersChanged?.call(
      name: _name,
      difficulty: _difficulty,
      equipmentId: _equipmentId,
      isFavourite: _isFavourite,
      createdBy: _createdBy,
    );
  }

  void _submit() {
    if (widget.isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    _formKey.currentState!.save();
    widget.onSubmit(
      name: _name,
      difficulty: _difficulty,
      muscleGroup: _muscleGroup,
      equipmentId: _equipmentId,
      isFavourite: _isFavourite,
      createdBy: _createdBy,
    );
  }
}
