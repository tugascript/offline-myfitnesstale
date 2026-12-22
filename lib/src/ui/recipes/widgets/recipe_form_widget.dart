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

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_input.dart';
import '../../../data/repositories/recipes/inputs/recipe_item_input.dart';
import '../../../utils/nullable.dart';
import '../../core/design_system/design_system.dart';
import '../../foods/view_models/food_cubit.dart';
import './recipe_draft_codec.dart';
import './recipe_ingredients_input.dart';

class RecipeFormWidget extends StatefulWidget {
  final RecipeDto? initialRecipe;
  final bool isLoading;
  final bool showSubmitButton;
  final ValueChanged<RecipeDraftSnapshot>? onSnapshotChanged;
  final ValueChanged<bool>? onLoadingChanged;
  final ValueChanged<RecipeInput> onSubmit;

  const RecipeFormWidget({
    super.key,
    this.initialRecipe,
    this.isLoading = false,
    this.showSubmitButton = true,
    this.onSnapshotChanged,
    this.onLoadingChanged,
    required this.onSubmit,
  });

  @override
  State<RecipeFormWidget> createState() => RecipeFormWidgetState();
}

class RecipeFormWidgetState extends State<RecipeFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final _ingredientsKey = GlobalKey<RecipeIngredientsInputState>();

  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _servingsYieldController;

  late List<RecipeItemInput> _items;
  late List<RecipeItemDraftSnapshot> _itemDraftRows;
  late bool _hasIngredientRows;
  String? _ingredientsError;
  List<FoodDto> _selectorFoods = const [];
  List<FoodDto> _referencedFoods = const [];
  int _activeFoodFetches = 0;
  bool _suppressSnapshot = false;

  bool get _isLoadingFoods => _activeFoodFetches > 0;

  void _notifyLoadingChanged() {
    widget.onLoadingChanged?.call(_isLoadingFoods);
  }

  List<int> _collectUnhydratedFoodIds(
    Iterable<({int? foodId, int? portionId})> refs,
    List<FoodDto> currentFoods,
  ) {
    final foodById = {for (final f in currentFoods) f.id: f};
    final ids = <int>{};
    for (final ref in refs) {
      final foodId = ref.foodId;
      if (foodId == null) continue;
      final cached = foodById[foodId];
      final missingFood = cached == null;
      final missingPortion =
          ref.portionId != null &&
          cached != null &&
          !cached.portions.any((p) => p.id == ref.portionId);
      if (missingFood || missingPortion) {
        ids.add(foodId);
      }
    }
    return ids.toList();
  }

  @override
  void initState() {
    super.initState();
    final r = widget.initialRecipe;
    _nameController = TextEditingController(text: r?.name ?? '');
    _descriptionController = TextEditingController(text: r?.description ?? '');
    _servingsYieldController = TextEditingController(
      text: r?.servingsYield.toString() ?? '1',
    );
    _items = [
      if (r != null)
        for (final item in r.items)
          RecipeItemInput(
            foodId: item.foodId,
            portionId: item.portionId,
            amount: item.amount,
          ),
    ];
    _itemDraftRows = [
      if (r != null)
        for (final item in r.items)
          RecipeItemDraftSnapshot(
            foodId: item.foodId,
            portionId: item.portionId,
            amount: item.amount.toString(),
          ),
    ];
    _hasIngredientRows = _items.isNotEmpty;

    _nameController.addListener(_emitSnapshot);
    _descriptionController.addListener(_emitSnapshot);
    _servingsYieldController.addListener(_emitSnapshot);

    _loadInitialFoods();
  }

  RecipeDraftSnapshot buildSnapshot() => RecipeDraftSnapshot(
    name: _nameController.text,
    description: _descriptionController.text,
    servingsYield: _servingsYieldController.text,
    items: List<RecipeItemDraftSnapshot>.from(_itemDraftRows),
  );

  void _emitSnapshot() {
    if (_suppressSnapshot) return;
    widget.onSnapshotChanged?.call(buildSnapshot());
  }

  void applySnapshot(RecipeDraftSnapshot snapshot) {
    _suppressSnapshot = true;
    try {
      setState(() {
        _nameController.text = snapshot.name;
        _descriptionController.text = snapshot.description;
        _servingsYieldController.text = snapshot.servingsYield;
        _itemDraftRows = List<RecipeItemDraftSnapshot>.from(snapshot.items);
        _hasIngredientRows = snapshot.items.isNotEmpty;
        _ingredientsError = null;
      });
      _ingredientsKey.currentState?.applyItems(snapshot.items);

      final foodCubit = context.read<FoodCubit>();
      final missingIds = _collectUnhydratedFoodIds(
        snapshot.items.map(
          (item) => (foodId: item.foodId, portionId: item.portionId),
        ),
        _mergeFoods(foodCubit.state.foods),
      );
      if (missingIds.isNotEmpty) {
        final wasLoading = _isLoadingFoods;
        setState(() => _activeFoodFetches++);
        if (!wasLoading) _notifyLoadingChanged();
        unawaited(
          _fetchAdditionalFoods(
            foodCubit: foodCubit,
            loadUnfiltered: false,
            referencedIds: missingIds,
          ),
        );
      }
    } finally {
      _suppressSnapshot = false;
    }
  }

  void _loadInitialFoods() {
    final foodCubit = context.read<FoodCubit>();
    final foodState = foodCubit.state;
    final pagination = foodState.foodPagination;

    final hasBrowseFilter =
        pagination.name.trim().isNotEmpty ||
        pagination.category != null ||
        pagination.isFavorite ||
        (pagination.total > foodState.foods.length &&
            foodState.foods.length < 100);

    if (foodState.foods.isEmpty && !hasBrowseFilter) {
      foodCubit.getFoods(limit: 100);
    }

    final missingOrUnhydratedIds = _collectUnhydratedFoodIds(
      (widget.initialRecipe?.items ?? const <RecipeItemDto>[]).map(
        (item) => (foodId: item.foodId, portionId: item.portionId),
      ),
      _mergeFoods(foodState.foods),
    );

    if (!hasBrowseFilter && missingOrUnhydratedIds.isEmpty) {
      return;
    }

    _activeFoodFetches++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _notifyLoadingChanged();
      }
    });
    unawaited(
      _fetchAdditionalFoods(
        foodCubit: foodCubit,
        loadUnfiltered: hasBrowseFilter,
        referencedIds: missingOrUnhydratedIds,
      ),
    );
  }

  Future<void> _fetchAdditionalFoods({
    required FoodCubit foodCubit,
    required bool loadUnfiltered,
    required List<int> referencedIds,
  }) async {
    try {
      final selectorFuture = loadUnfiltered
          ? foodCubit.getUnfilteredFoods(limit: 100)
          : Future.value(const <FoodDto>[]);
      final referencedFuture = referencedIds.isNotEmpty
          ? foodCubit.getFoodsByIds(referencedIds)
          : Future.value(const <FoodDto>[]);

      final results = await Future.wait([selectorFuture, referencedFuture]);
      if (!mounted) return;
      setState(() {
        if (loadUnfiltered) {
          _selectorFoods = results[0];
        }
        if (results[1].isNotEmpty) {
          final mergedById = {
            for (final f in _referencedFoods) f.id: f,
            for (final f in results[1]) f.id: f,
          };
          _referencedFoods = mergedById.values.toList();
        }
      });
    } finally {
      if (mounted) {
        final wasLoading = _isLoadingFoods;
        setState(() {
          if (_activeFoodFetches > 0) {
            _activeFoodFetches--;
          }
        });
        if (wasLoading && !_isLoadingFoods) {
          _notifyLoadingChanged();
        }
      }
    }
  }

  List<FoodDto> _mergeFoods(List<FoodDto> cubitFoods) {
    final base = _selectorFoods.isNotEmpty ? _selectorFoods : cubitFoods;
    if (_referencedFoods.isEmpty) {
      return base;
    }
    final referencedById = {for (final f in _referencedFoods) f.id: f};
    final seenIds = <int>{};
    final merged = <FoodDto>[];
    for (final food in base) {
      seenIds.add(food.id);
      merged.add(referencedById[food.id] ?? food);
    }
    for (final food in _referencedFoods) {
      if (!seenIds.contains(food.id)) {
        merged.add(food);
      }
    }
    return merged;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _servingsYieldController.dispose();
    super.dispose();
  }

  bool submit() {
    if (_isLoadingFoods) {
      return false;
    }
    final isFormValid = _formKey.currentState!.validate();
    if (!_hasIngredientRows) {
      setState(() {
        _ingredientsError = 'Please add at least one ingredient';
      });
      return false;
    }
    if (_ingredientsKey.currentState?.hasUnresolvedPortions ?? false) {
      setState(() {
        _ingredientsError = 'Resolve removed portions before saving';
      });
      return false;
    }
    if (!isFormValid || _items.isEmpty) {
      return false;
    }

    setState(() {
      _ingredientsError = null;
    });

    widget.onSubmit(
      RecipeInput(
        name: _nameController.text.trim(),
        description: Nullable(
          _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
        ),
        servingsYield: int.tryParse(_servingsYieldController.text.trim()) ?? 1,
        items: _items,
      ),
    );
    return true;
  }

  void _submit() {
    submit();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final cubitFoods = context.select((FoodCubit cubit) => cubit.state.foods);
    final foods = _mergeFoods(cubitFoods);
    final effectiveLoading = widget.isLoading || _isLoadingFoods;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSection(
            title: 'Details',
            icon: Icons.menu_book_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextFormField(
                  key: const ValueKey('recipe-form-name-input'),
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _nameController,
                  labelText: 'Recipe Name *',
                  hintText: 'Enter recipe name',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  key: const ValueKey('recipe-form-desc-input'),
                  filled: true,
                  isLoading: widget.isLoading,
                  controller: _descriptionController,
                  maxLines: 2,
                  labelText: 'Description (optional)',
                ),
                SizedBox(height: sizes.spacing),
                AppTextFormField(
                  key: const ValueKey('recipe-form-servings-input'),
                  filled: true,
                  maxLines: 1,
                  isLoading: widget.isLoading,
                  controller: _servingsYieldController,
                  keyboardType: TextInputType.number,
                  labelText: 'Servings Yield *',
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Required';
                    final n = int.tryParse(v.trim());
                    if (n == null || n < 1) return 'Min 1';
                    return null;
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppFormSection(
            title: 'Ingredients',
            icon: Icons.kitchen_outlined,
            borderColor: _ingredientsError != null ? colors.danger : null,
            child: RecipeIngredientsInput(
              key: _ingredientsKey,
              foods: foods,
              initialItems: widget.initialRecipe?.items ?? const [],
              isLoading: effectiveLoading,
              errorText: _ingredientsError,
              onChanged: (items, hasRows) {
                _items = items;
                _hasIngredientRows = hasRows;
                if (hasRows && _ingredientsError != null) {
                  setState(() {
                    _ingredientsError = null;
                  });
                }
              },
              onDraftRowsChanged: (rows) {
                if (listEquals(_itemDraftRows, rows)) return;
                _itemDraftRows = rows;
                _emitSnapshot();
              },
            ),
          ),
          if (widget.showSubmitButton) ...[
            SizedBox(height: sizes.spacing),
            AppElevatedButton(
              key: const ValueKey('recipe-form-save-btn'),
              isLoading: effectiveLoading,
              onPressed: _submit,
              label: widget.initialRecipe != null
                  ? 'Update Recipe'
                  : 'Create Recipe',
              icon: Icons.save,
            ),
          ],
        ],
      ),
    );
  }
}
