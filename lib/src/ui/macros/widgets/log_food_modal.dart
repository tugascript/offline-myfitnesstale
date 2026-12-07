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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/macros/inputs/quick_food_log_input.dart';
import '../../../data/utils/enums.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_dropdown.dart';
import '../../core/widgets/layout/app_elevated_button.dart';
import '../../core/widgets/layout/app_modal.dart';
import '../../core/widgets/layout/app_outlined_button.dart';
import '../../core/widgets/layout/app_text_form_field.dart';
import '../../foods/view_models/food_cubit.dart';
import '../../recipes/view_models/recipe_cubit.dart';
import '../view_models/macro_tracking_cubit.dart';
import './quick_add_food_form.dart';

class LogFoodModal extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final MealType initialMealType;
  final DateTime selectedDate;
  final TimeOfDay? initialTime;

  const LogFoodModal({
    super.key,
    required this.sizes,
    this.initialMealType = MealType.snack,
    this.initialTime,
    required this.selectedDate,
  });

  @override
  State<LogFoodModal> createState() => _LogFoodModalState();
}

class _LogFoodModalState extends State<LogFoodModal>
    with SingleTickerProviderStateMixin {
  final _foodFormKey = GlobalKey<FormState>();
  final _recipeFormKey = GlobalKey<FormState>();
  late TabController _tabController;
  late DateTime _logDateTime;

  int? _selectedFoodId;
  int? _selectedPortionId;
  final TextEditingController _amountController = TextEditingController(
    text: '100',
  );

  int? _selectedRecipeId;
  final TextEditingController _servingsController = TextEditingController(
    text: '1',
  );

  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);

    // Hour actions prefill their time; the global action uses the current time.
    final now = DateTime.now();
    _logDateTime = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
      widget.initialTime?.hour ?? now.hour,
      widget.initialTime?.minute ?? now.minute,
    );

    // Ensure foods and recipes are loaded
    final foodState = context.read<FoodCubit>().state;
    if (foodState.foods.isEmpty) {
      context.read<FoodCubit>().getFoods(limit: 100);
    }
    final recipeState = context.read<RecipeCubit>().state;
    if (recipeState.recipes.isEmpty) {
      context.read<RecipeCubit>().getRecipes(limit: 100);
    }
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging && _error != null && mounted) {
      setState(() => _error = null);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _amountController.dispose();
    _servingsController.dispose();
    super.dispose();
  }

  String? _validatePositiveWholeNumber(String? value) {
    final number = int.tryParse((value ?? '').trim());
    if (number == null || number <= 0) {
      return 'Enter a positive whole number';
    }
    return null;
  }

  Future<bool> _runSubmission(Future<bool> Function() action) async {
    if (_isSubmitting) return false;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      return await action();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _submitFoodOrRecipe({
    required Future<bool> Function(MacroTrackingCubit cubit) action,
    required String fallbackError,
  }) async {
    final cubit = context.read<MacroTrackingCubit>();
    final success = await _runSubmission(() => action(cubit));
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _error = cubit.state.error?.description ?? fallbackError;
    });
  }

  Future<void> _logFood() async {
    if (_isSubmitting) return;
    if (_selectedFoodId == null) {
      setState(() => _error = 'Please select a food');
      return;
    }
    if (!(_foodFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final amt = int.parse(_amountController.text.trim());
    await _submitFoodOrRecipe(
      action: (cubit) => cubit.logFoodItem(
        mealType: widget.initialMealType,
        foodId: _selectedFoodId!,
        amount: amt,
        portionId: _selectedPortionId,
        logTime: _logDateTime,
      ),
      fallbackError: 'Could not log food. Please try again.',
    );
  }

  Future<void> _logRecipe() async {
    if (_isSubmitting) return;
    if (_selectedRecipeId == null) {
      setState(() => _error = 'Please select a recipe');
      return;
    }
    if (!(_recipeFormKey.currentState?.validate() ?? false)) {
      return;
    }

    final servings = int.parse(_servingsController.text.trim());
    await _submitFoodOrRecipe(
      action: (cubit) => cubit.logRecipe(
        mealType: widget.initialMealType,
        recipeId: _selectedRecipeId!,
        servings: servings,
        logTime: _logDateTime,
      ),
      fallbackError: 'Could not log recipe. Please try again.',
    );
  }

  Future<bool> _logQuickFood(QuickFoodLogInput input) async {
    final cubit = context.read<MacroTrackingCubit>();
    final success = await _runSubmission(
      () => cubit.logQuickFood(
        input,
        logTime: _logDateTime,
        mealType: widget.initialMealType,
      ),
    );
    if (success && mounted) Navigator.of(context).pop();
    return success;
  }

  Future<void> _pickTime() async {
    if (_isSubmitting) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_logDateTime),
    );
    if (time != null && mounted) {
      setState(() {
        _logDateTime = DateTime(
          _logDateTime.year,
          _logDateTime.month,
          _logDateTime.day,
          time.hour,
          time.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foods = context.watch<FoodCubit>().state.foods;
    final recipes = context.watch<RecipeCubit>().state.recipes;

    final validFoodId =
        _selectedFoodId != null && foods.any((f) => f.id == _selectedFoodId)
        ? _selectedFoodId
        : null;

    FoodDto? currentFood;
    if (validFoodId != null) {
      currentFood = foods.firstWhere((f) => f.id == validFoodId);
    }

    final validPortionId =
        currentFood != null &&
            _selectedPortionId != null &&
            currentFood.portions.any((p) => p.id == _selectedPortionId)
        ? _selectedPortionId
        : null;

    final validRecipeId =
        _selectedRecipeId != null &&
            recipes.any((r) => r.id == _selectedRecipeId)
        ? _selectedRecipeId
        : null;

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        sizes: widget.sizes,
        title: 'Log Nutrition',
        icon: Icons.restaurant_menu,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.sizes.modalMaxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                DateFormat('EEE, MMM d, yyyy').format(_logDateTime),
                style: TextStyle(
                  fontSize: widget.sizes.fontSize,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: widget.sizes.halfSpacing),
              AppOutlinedButton(
                key: const ValueKey('log-food-time-btn'),
                sizes: widget.sizes,
                isLoading: _isSubmitting,
                isDense: true,
                icon: Icons.access_time,
                label: DateFormat('HH:mm').format(_logDateTime),
                onPressed: _pickTime,
              ),
              SizedBox(height: widget.sizes.spacing),
              IgnorePointer(
                ignoring: _isSubmitting,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: false,
                  tabAlignment: TabAlignment.fill,
                  padding: EdgeInsets.zero,
                  labelColor: theme.colorScheme.primary,
                  unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                  labelPadding: EdgeInsets.symmetric(
                    horizontal: widget.sizes.quarterSpacing,
                  ),
                  labelStyle: TextStyle(
                    fontSize: widget.sizes.fontSize,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                  unselectedLabelStyle: TextStyle(
                    fontSize: widget.sizes.fontSize,
                    fontWeight: FontWeight.w500,
                    height: 1,
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: UnderlineTabIndicator(
                    borderSide: BorderSide(
                      color: theme.colorScheme.primary,
                      width: widget.sizes.quarterSpacing,
                    ),
                    borderRadius: BorderRadius.zero,
                    insets: EdgeInsets.zero,
                  ),
                  tabs: [
                    for (final label in ['Food', 'Recipe', 'Quick Add'])
                      Tab(
                        height:
                            MediaQuery.textScalerOf(context)
                                    .scale(widget.sizes.fontSize) *
                                3 +
                            widget.sizes.spacing,
                        child: Text(label, textAlign: TextAlign.center),
                      ),
                  ],
                ),
              ),
              SizedBox(height: widget.sizes.spacing),
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Visibility(
                      visible: _tabController.index == 2,
                      maintainState: true,
                      child: QuickAddFoodForm(
                        sizes: widget.sizes,
                        onSubmit: _logQuickFood,
                      ),
                    ),
                    if (_tabController.index == 0)
                      Form(
                        key: _foodFormKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppDropdown<int>(
                              key: const ValueKey('log-food-select-dropdown'),
                              filled: true,
                              value: validFoodId,
                              emptyLabel: 'Select Food',
                              labelText: 'Select Food',
                              showEmptyValue: false,
                              items: foods.map((f) => f.id).toList(),
                              labelBuilder: (id) =>
                                  foods.firstWhere((f) => f.id == id).name,
                              fontSize: widget.sizes.fontSize,
                              padding: widget.sizes.padding,
                              isLoading: _isSubmitting,
                              onChanged: (val) {
                                final previousPortionId = _selectedPortionId;
                                setState(() {
                                  _selectedFoodId = val;
                                  _selectedPortionId = null;
                                  if (previousPortionId != null &&
                                      _amountController.text.trim() == '1') {
                                    _amountController.text = '100';
                                  }
                                  _error = null;
                                });
                              },
                              onSaved: (_) {},
                            ),
                            SizedBox(height: widget.sizes.spacing),
                            if (currentFood != null &&
                                currentFood.portions.isNotEmpty) ...[
                              AppDropdown<int>(
                                key: const ValueKey(
                                  'log-food-portion-dropdown',
                                ),
                                filled: true,
                                value: validPortionId,
                                emptyLabel: 'Grams',
                                labelText: 'Portion',
                                showEmptyValue: true,
                                items: currentFood.portions
                                    .map((p) => p.id)
                                    .toList(),
                                labelBuilder: (id) {
                                  final portion = currentFood!.portions
                                      .firstWhere((p) => p.id == id);
                                  return '${portion.portionName} (${portion.gramWeight}g)';
                                },
                                fontSize: widget.sizes.fontSize,
                                padding: widget.sizes.padding,
                                isLoading: _isSubmitting,
                                onChanged: (val) {
                                  final previousPortionId = _selectedPortionId;
                                  setState(() {
                                    _selectedPortionId = val;
                                    final trimmed = _amountController.text
                                        .trim();
                                    if (previousPortionId == null &&
                                        val != null &&
                                        trimmed == '100') {
                                      _amountController.text = '1';
                                    } else if (previousPortionId != null &&
                                        val == null &&
                                        trimmed == '1') {
                                      _amountController.text = '100';
                                    }
                                    _error = null;
                                  });
                                },
                                onSaved: (_) {},
                              ),
                              SizedBox(height: widget.sizes.spacing),
                            ],
                            AppTextFormField(
                              filled: true,
                              fontSize: widget.sizes.fontSize,
                              padding: widget.sizes.padding,
                              isLoading: _isSubmitting,
                              key: const ValueKey('log-food-amount-input'),
                              controller: _amountController,
                              keyboardType: TextInputType.number,
                              labelText: validPortionId == null
                                  ? 'Amount (grams)'
                                  : 'Portion Count',
                              validator: _validatePositiveWholeNumber,
                            ),
                            if (_error != null) ...[
                              SizedBox(height: widget.sizes.halfSpacing),
                              Text(
                                _error!,
                                key: const ValueKey('log-food-error'),
                                style: TextStyle(
                                  fontSize: widget.sizes.smallFontSize,
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            SizedBox(height: widget.sizes.inputSpacing),
                            AppElevatedButton(
                              key: const ValueKey('log-food-confirm-btn'),
                              isLoading: _isSubmitting,
                              sizes: widget.sizes,
                              onPressed: _logFood,
                              label: 'Log Food',
                              icon: Icons.add,
                            ),
                          ],
                        ),
                      )
                    else if (_tabController.index == 1)
                      Form(
                        key: _recipeFormKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppDropdown<int>(
                              key: const ValueKey('log-recipe-select-dropdown'),
                              filled: true,
                              value: validRecipeId,
                              emptyLabel: 'Select Recipe',
                              labelText: 'Select Recipe',
                              showEmptyValue: false,
                              items: recipes.map((r) => r.id).toList(),
                              labelBuilder: (id) {
                                final recipe = recipes.firstWhere(
                                  (r) => r.id == id,
                                );
                                return '${recipe.name} (${recipe.servingCalories} kcal/serv)';
                              },
                              fontSize: widget.sizes.fontSize,
                              padding: widget.sizes.padding,
                              isLoading: _isSubmitting,
                              onChanged: (val) {
                                setState(() {
                                  _selectedRecipeId = val;
                                  _error = null;
                                });
                              },
                              onSaved: (_) {},
                            ),
                            SizedBox(height: widget.sizes.spacing),
                            AppTextFormField(
                              filled: true,
                              fontSize: widget.sizes.fontSize,
                              padding: widget.sizes.padding,
                              isLoading: _isSubmitting,
                              key: const ValueKey('log-recipe-servings-input'),
                              controller: _servingsController,
                              keyboardType: TextInputType.number,
                              labelText: 'Number of Servings',
                              validator: _validatePositiveWholeNumber,
                            ),
                            if (_error != null) ...[
                              SizedBox(height: widget.sizes.halfSpacing),
                              Text(
                                _error!,
                                key: const ValueKey('log-recipe-error'),
                                style: TextStyle(
                                  fontSize: widget.sizes.smallFontSize,
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            SizedBox(height: widget.sizes.inputSpacing),
                            AppElevatedButton(
                              key: const ValueKey('log-recipe-confirm-btn'),
                              isLoading: _isSubmitting,
                              sizes: widget.sizes,
                              onPressed: _logRecipe,
                              label: 'Log Recipe',
                              icon: Icons.add,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
