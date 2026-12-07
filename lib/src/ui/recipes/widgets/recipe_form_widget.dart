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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_input.dart';
import '../../../data/repositories/recipes/inputs/recipe_item_input.dart';
import '../../../utils/nullable.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_elevated_button.dart';
import '../../core/widgets/layout/app_text_form_field.dart';
import '../../foods/view_models/food_cubit.dart';
import './recipe_ingredients_input.dart';

class RecipeFormWidget extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final RecipeDto? initialRecipe;
  final bool isLoading;
  final ValueChanged<RecipeInput> onSubmit;

  const RecipeFormWidget({
    super.key,
    required this.sizes,
    this.initialRecipe,
    this.isLoading = false,
    required this.onSubmit,
  });

  @override
  State<RecipeFormWidget> createState() => _RecipeFormWidgetState();
}

class _RecipeFormWidgetState extends State<RecipeFormWidget> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _servingsYieldController;

  late List<RecipeItemInput> _items;
  late bool _hasIngredientRows;
  String? _ingredientsError;
  List<FoodDto> _selectorFoods = const [];
  List<FoodDto> _referencedFoods = const [];
  bool _isLoadingFoods = false;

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
    _hasIngredientRows = _items.isNotEmpty;

    _loadInitialFoods();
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

    final foodById = {for (final f in foodState.foods) f.id: f};
    final missingOrUnhydratedIds = <int>{};
    for (final item in widget.initialRecipe?.items ?? const <RecipeItemDto>[]) {
      final cached = foodById[item.foodId];
      final missingFood = cached == null;
      final missingPortion =
          item.portionId != null &&
          cached != null &&
          !cached.portions.any((p) => p.id == item.portionId);
      if (missingFood || missingPortion) {
        missingOrUnhydratedIds.add(item.foodId);
      }
    }

    if (!hasBrowseFilter && missingOrUnhydratedIds.isEmpty) {
      return;
    }

    _isLoadingFoods = true;
    unawaited(
      _fetchAdditionalFoods(
        foodCubit: foodCubit,
        loadUnfiltered: hasBrowseFilter,
        referencedIds: missingOrUnhydratedIds.toList(),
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
        _selectorFoods = results[0];
        _referencedFoods = results[1];
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingFoods = false;
        });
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
      final hydrated = referencedById[food.id];
      if (hydrated != null &&
          food.portions.isEmpty &&
          hydrated.portions.isNotEmpty) {
        merged.add(hydrated);
      } else {
        merged.add(food);
      }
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

  void _submit() {
    final isFormValid = _formKey.currentState!.validate();
    if (!_hasIngredientRows) {
      setState(() {
        _ingredientsError = 'Please add at least one ingredient';
      });
      return;
    }
    if (!isFormValid || _items.isEmpty) {
      return;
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
  }

  @override
  Widget build(BuildContext context) {
    final cubitFoods = context.watch<FoodCubit>().state.foods;
    final foods = _mergeFoods(cubitFoods);
    final effectiveLoading = widget.isLoading || _isLoadingFoods;
    final fontSize = widget.sizes.subtitleFontSize;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextFormField(
            key: const ValueKey('recipe-form-name-input'),
            filled: true,
            maxLines: 1,
            fontSize: fontSize,
            padding: widget.sizes.padding,
            isLoading: widget.isLoading,
            controller: _nameController,
            labelText: 'Recipe Name *',
            hintText: 'Enter recipe name',
            validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
          ),
          SizedBox(height: widget.sizes.spacing),
          AppTextFormField(
            key: const ValueKey('recipe-form-desc-input'),
            filled: true,
            fontSize: fontSize,
            padding: widget.sizes.padding,
            isLoading: widget.isLoading,
            controller: _descriptionController,
            maxLines: 2,
            labelText: 'Description (optional)',
          ),
          SizedBox(height: widget.sizes.spacing),
          AppTextFormField(
            key: const ValueKey('recipe-form-servings-input'),
            filled: true,
            maxLines: 1,
            fontSize: fontSize,
            padding: widget.sizes.padding,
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
          SizedBox(height: widget.sizes.spacing),
          RecipeIngredientsInput(
            sizes: widget.sizes,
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
          ),
          SizedBox(height: widget.sizes.spacing),
          AppElevatedButton(
            key: const ValueKey('recipe-form-save-btn'),
            isLoading: effectiveLoading,
            sizes: widget.sizes,
            onPressed: _submit,
            label: widget.initialRecipe != null
                ? 'Update Recipe'
                : 'Create Recipe',
            icon: Icons.save,
          ),
        ],
      ),
    );
  }
}
