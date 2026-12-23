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

import '../../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/repositories/macros/inputs/quick_food_log_input.dart';
import '../../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../../data/utils/dates.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../foods/view_models/food_cubit.dart';
import '../../../recipes/view_models/recipe_cubit.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../food_quantity_fields.dart';
import '../quick_add_macro_fields.dart';
import '../recipe_servings_fields.dart';

enum _EditEntryMode { food, recipe, quickAdd }

/// Bottom sheet for editing a logged nutrition entry from the timeline,
/// supporting Food (time/portion/amount), Recipe (time/servings), and Quick Add
/// or deleted-source fallback (time/name/macros/calories).
class EditMealLogItemSheet extends StatefulWidget {
  final MealLogDto meal;
  final MealLogItemDto item;

  const EditMealLogItemSheet({
    super.key,
    required this.meal,
    required this.item,
  });

  static Future<bool?> show(
    BuildContext context, {
    required MealLogDto meal,
    required MealLogItemDto item,
  }) {
    return showAppBottomSheet<bool>(
      context: context,
      enableDrag: false,
      builder: (_) => EditMealLogItemSheet(meal: meal, item: item),
    );
  }

  @override
  State<EditMealLogItemSheet> createState() => _EditMealLogItemSheetState();
}

class _EditMealLogItemSheetState extends State<EditMealLogItemSheet> {
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  final _formKey = GlobalKey<FormState>();
  late DateTime _logDateTime;
  DateTime? _filedDate;
  bool _timeChanged = false;
  late _EditEntryMode _mode;
  bool _isLoadingSource = false;
  String? _loadSourceError;
  bool _isSubmitting = false;
  String? _error;

  // Lazily allocated controllers per active mode.
  FoodDto? _food;
  int? _selectedPortionId;
  bool _needsUnitConfirmation = false;
  bool _unitConfirmed = false;
  TextEditingController? _amountController;

  RecipeDto? _recipe;
  TextEditingController? _servingsController;

  TextEditingController? _nameController;
  TextEditingController? _proteinController;
  TextEditingController? _carbsController;
  TextEditingController? _fatController;
  TextEditingController? _caloriesController;
  bool _calculateCalories = false;

  @override
  void initState() {
    super.initState();
    _logDateTime = widget.meal.logTime.toLocal();
    final selectedDailyLog = context
        .read<MacroTrackingCubit>()
        .state
        .selectedDailyLog;
    if (selectedDailyLog != null &&
        selectedDailyLog.id == widget.meal.dailyLogId) {
      _filedDate = DateUtilities.convertNumericDate(selectedDailyLog.date);
    }
    _selectedPortionId = widget.item.portionId;

    if (widget.item.foodId != null) {
      _mode = _EditEntryMode.food;
      final cached = context
          .read<FoodCubit>()
          .state
          .foods
          .where((f) => f.id == widget.item.foodId)
          .firstOrNull;
      if (cached != null) {
        _applyLoadedFood(cached);
      } else {
        _isLoadingSource = true;
        _loadFoodSource(widget.item.foodId!);
      }
    } else if (widget.meal.recipeId != null && widget.meal.items.length == 1) {
      _mode = _EditEntryMode.recipe;
      final cached = context
          .read<RecipeCubit>()
          .state
          .recipes
          .where((r) => r.id == widget.meal.recipeId)
          .firstOrNull;
      if (cached != null) {
        _recipe = cached;
        _ensureRecipeControllers();
      } else {
        _isLoadingSource = true;
        _loadRecipeSource(widget.meal.recipeId!);
      }
    } else {
      _mode = _EditEntryMode.quickAdd;
      _ensureQuickAddControllers();
    }
  }

  void _ensureFoodControllers() {
    _amountController ??= TextEditingController(
      text: widget.item.amount.toString(),
    )..addListener(_clearErrorIfNeeded);
  }

  void _ensureRecipeControllers() {
    _servingsController ??= TextEditingController(
      text: widget.item.amount.toString(),
    )..addListener(_clearErrorIfNeeded);
  }

  void _ensureQuickAddControllers() {
    if (_nameController != null) return;
    _nameController = TextEditingController(text: widget.item.loggedFoodName)
      ..addListener(_clearErrorIfNeeded);
    _proteinController = TextEditingController(
      text: widget.item.loggedProtein.toString(),
    )..addListener(_onQuickMacroChanged);
    _carbsController = TextEditingController(
      text: widget.item.loggedCarbs.toString(),
    )..addListener(_onQuickMacroChanged);
    _fatController = TextEditingController(
      text: widget.item.loggedFat.toString(),
    )..addListener(_onQuickMacroChanged);
    _caloriesController = TextEditingController(
      text: widget.item.loggedCalories.toString(),
    )..addListener(_clearErrorIfNeeded);

    final computed = Converters.macrosToCalories(
      protein: widget.item.loggedProtein,
      carbs: widget.item.loggedCarbs,
      fats: widget.item.loggedFat,
    );
    _calculateCalories = widget.item.loggedCalories == computed;
  }

  void _applyLoadedFood(FoodDto loaded) {
    _food = loaded;
    final originalPortionId = widget.item.portionId;
    final hasMissingPortion =
        originalPortionId != null &&
        !loaded.portions.any((p) => p.id == originalPortionId);
    if (hasMissingPortion) {
      _selectedPortionId = null;
    }

    var suspectedLostPortion = false;
    if (originalPortionId == null &&
        widget.item.amount > 0 &&
        widget.item.loggedCalories > 0) {
      final gramsPreview = calculateFoodMacroPreview(
        food: loaded,
        amountText: widget.item.amount.toString(),
        portionId: null,
      );
      if (gramsPreview == null ||
          gramsPreview.calories == 0 ||
          widget.item.loggedCalories >= gramsPreview.calories * 2) {
        suspectedLostPortion = true;
      }
    }
    _needsUnitConfirmation = hasMissingPortion || suspectedLostPortion;
    _unitConfirmed = false;
    _ensureFoodControllers();
  }

  @override
  void dispose() {
    _amountController?.dispose();
    _servingsController?.dispose();
    _nameController?.dispose();
    _proteinController?.dispose();
    _carbsController?.dispose();
    _fatController?.dispose();
    _caloriesController?.dispose();
    super.dispose();
  }

  Future<void> _loadSource<T>(
    Future<({T? item, bool notFound})> Function() fetch,
    void Function(T) onLoaded,
  ) async {
    final result = await fetch();
    if (!mounted) return;
    setState(() {
      _isLoadingSource = false;
      if (result.item case final loaded?) {
        _loadSourceError = null;
        onLoaded(loaded);
      } else if (result.notFound) {
        _loadSourceError = null;
        _mode = _EditEntryMode.quickAdd;
        _ensureQuickAddControllers();
      } else {
        _loadSourceError = 'Could not load entry nutrition details.';
      }
    });
  }

  void _retryLoadSource() {
    setState(() {
      _isLoadingSource = true;
      _loadSourceError = null;
    });
    if (_mode == _EditEntryMode.recipe && widget.meal.recipeId != null) {
      _loadRecipeSource(widget.meal.recipeId!);
    } else if (_mode == _EditEntryMode.food && widget.item.foodId != null) {
      _loadFoodSource(widget.item.foodId!);
    }
  }

  Future<void> _loadFoodSource(int foodId) =>
      _loadSource(() => context.read<FoodCubit>().getFoodById(foodId), (f) {
        _applyLoadedFood(f);
      });

  Future<void> _loadRecipeSource(int recipeId) => _loadSource(
    () => context.read<RecipeCubit>().getRecipeSummary(recipeId),
    (r) {
      _recipe = r;
      _ensureRecipeControllers();
    },
  );

  void _clearErrorIfNeeded() {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  void _onQuickMacroChanged() {
    _clearErrorIfNeeded();
    final caloriesController = _caloriesController;
    final proteinController = _proteinController;
    final carbsController = _carbsController;
    final fatController = _fatController;
    if (caloriesController == null ||
        proteinController == null ||
        carbsController == null ||
        fatController == null) {
      return;
    }
    syncAutoCaloriesController(
      enabled: _calculateCalories,
      protein: proteinController,
      carbs: carbsController,
      fat: fatController,
      calories: caloriesController,
    );
  }

  void _onTimeSelected(TimeOfDay time) {
    if (_isSubmitting || !mounted) return;
    final baseDate = _filedDate ?? _logDateTime;
    setState(() {
      _timeChanged = true;
      _logDateTime = DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting || _isLoadingSource) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final effectiveLogTime = _timeChanged ? _logDateTime : null;
    int? parsedFoodAmount;
    int? effectiveFoodPortionId = _selectedPortionId;
    if (_mode == _EditEntryMode.food) {
      parsedFoodAmount = int.parse(_amountController!.text.trim());
      if (_needsUnitConfirmation && !_unitConfirmed) {
        if (parsedFoodAmount == widget.item.amount) {
          // Preserve the stored nutrition snapshot when only saving time.
          effectiveFoodPortionId = widget.item.portionId;
        } else {
          setState(() {
            _error = 'Confirm the unit (grams or a portion) before changing the amount.';
          });
          return;
        }
      }
    }

    final cubit = context.read<MacroTrackingCubit>();
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final bool success = switch (_mode) {
      _EditEntryMode.food => await cubit.updateLoggedFoodItem(
        itemId: widget.item.id,
        amount: parsedFoodAmount!,
        portionId: effectiveFoodPortionId,
        logTime: effectiveLogTime,
      ),
      _EditEntryMode.recipe => await cubit.updateLoggedRecipeItem(
        itemId: widget.item.id,
        servings: int.parse(_servingsController!.text.trim()),
        logTime: effectiveLogTime,
      ),
      _EditEntryMode.quickAdd => await cubit.updateQuickFoodItem(
        itemId: widget.item.id,
        logTime: effectiveLogTime,
        input: QuickFoodLogInput(
          name: _nameController!.text.trim(),
          calories: int.parse(_caloriesController!.text.trim()),
          protein: int.parse(_proteinController!.text.trim()),
          carbs: int.parse(_carbsController!.text.trim()),
          fat: int.parse(_fatController!.text.trim()),
        ),
      ),
    };

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isSubmitting = false;
      _error =
          cubit.state.error?.description ??
          'Could not save changes. Please try again.';
    });
  }

  MacroPreviewData _savedSnapshotPreview() => MacroPreviewData(
    calories: widget.item.loggedCalories,
    protein: widget.item.loggedProtein,
    carbs: widget.item.loggedCarbs,
    fat: widget.item.loggedFat,
    detail: 'Saved snapshot',
  );

  MacroPreviewData? _foodPreviewOverride(String amountText, int? portionId) {
    final amount = int.tryParse(amountText.trim());
    if (amount == null || amount != widget.item.amount) return null;
    if (_needsUnitConfirmation && !_unitConfirmed) {
      return _savedSnapshotPreview();
    }
    if (portionId == widget.item.portionId) {
      return _savedSnapshotPreview();
    }
    return null;
  }

  MacroPreviewData? _recipePreviewOverride(String servingsText) {
    final servings = int.tryParse(servingsText.trim());
    if (servings == widget.item.amount) {
      return _savedSnapshotPreview();
    }
    return null;
  }

  Widget _buildQuickAddFields(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextFormField(
          key: const ValueKey('edit-log-name-input'),
          filled: true,
          isLoading: _isSubmitting,
          controller: _nameController,
          labelText: 'Name *',
          validator: (value) =>
              value == null || value.trim().isEmpty ? 'Required' : null,
        ),
        SizedBox(height: sizes.spacing),
        QuickAddMacroFields(
          keyPrefix: 'edit-log',
          proteinController: _proteinController!,
          carbsController: _carbsController!,
          fatController: _fatController!,
          caloriesController: _caloriesController!,
          calculateCalories: _calculateCalories,
          isLoading: _isSubmitting,
          onCalculateCaloriesChanged: (value) {
            setState(() {
              _calculateCalories = value;
              _onQuickMacroChanged();
            });
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final title = switch (_mode) {
      _EditEntryMode.food => _food?.name ?? widget.item.loggedFoodName,
      _EditEntryMode.recipe => _recipe?.name ?? widget.item.loggedFoodName,
      _EditEntryMode.quickAdd => 'Edit Entry',
    };

    return PopScope(
      canPop: !_isSubmitting,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: AppBottomSheet(
          title: title,
          showCloseButton: !_isSubmitting,
          child: SingleChildScrollView(
            child: _isLoadingSource
                ? AppSkeleton(
                    enabled: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTimePickerField(
                          labelText: 'Time',
                          displayValue: _timeFormat.format(_logDateTime),
                          initialTime: TimeOfDay.fromDateTime(_logDateTime),
                          onTimeSelected: (_) {},
                        ),
                        SizedBox(height: sizes.spacing),
                        const AppTextFormField(
                          filled: true,
                          labelText: 'Amount',
                        ),
                        SizedBox(height: sizes.spacing),
                        const AppCallout(
                          tone: AppCalloutTone.neutral,
                          message: 'Loading entry nutrition details...',
                        ),
                      ],
                    ),
                  )
                : _loadSourceError != null
                ? AppErrorState(
                    title: 'Could not load entry',
                    description: _loadSourceError!,
                    actionLabel: 'Retry',
                    actionIcon: Icons.refresh,
                    onAction: _retryLoadSource,
                  )
                : Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTimePickerField(
                          key: const ValueKey('edit-log-time-btn'),
                          labelText: 'Time',
                          displayValue: _timeFormat.format(_logDateTime),
                          initialTime: TimeOfDay.fromDateTime(_logDateTime),
                          isLoading: _isSubmitting,
                          onTimeSelected: _onTimeSelected,
                        ),
                        SizedBox(height: sizes.spacing),
                        switch (_mode) {
                          _EditEntryMode.food => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_needsUnitConfirmation &&
                                  !_unitConfirmed) ...[
                                AppCallout(
                                  key: const ValueKey('edit-log-unit-warning'),
                                  tone: AppCalloutTone.warning,
                                  icon: Icons.warning_amber_outlined,
                                  message: 'The original portion unit may have changed or been removed. Confirm the unit before changing the amount.',
                                ),
                                SizedBox(height: sizes.halfSpacing),
                                AppOutlinedButton(
                                  key: const ValueKey(
                                    'edit-log-confirm-grams-btn',
                                  ),
                                  isLoading: _isSubmitting,
                                  label: 'Confirm Grams',
                                  onPressed: () => setState(() {
                                    _selectedPortionId = null;
                                    _unitConfirmed = true;
                                    _error = null;
                                  }),
                                ),
                                SizedBox(height: sizes.spacing),
                              ],
                              FoodQuantityFields(
                                food: _food!,
                                amountController: _amountController!,
                                selectedPortionId: _selectedPortionId,
                                isLoading: _isSubmitting,
                                portionDropdownKey: const ValueKey(
                                  'edit-log-portion-dropdown',
                                ),
                                amountInputKey: const ValueKey(
                                  'edit-log-amount-input',
                                ),
                                previewKey: const ValueKey(
                                  'edit-log-macro-preview',
                                ),
                                onPortionChanged: (val) => setState(() {
                                  _selectedPortionId = val;
                                  _unitConfirmed = true;
                                  _error = null;
                                }),
                                previewOverride: _foodPreviewOverride,
                              ),
                            ],
                          ),
                          _EditEntryMode.recipe => RecipeServingsFields(
                            recipe: _recipe!,
                            servingsController: _servingsController!,
                            isLoading: _isSubmitting,
                            servingsInputKey: const ValueKey(
                              'edit-log-servings-input',
                            ),
                            previewKey: const ValueKey(
                              'edit-log-macro-preview',
                            ),
                            previewOverride: _recipePreviewOverride,
                          ),
                          _EditEntryMode.quickAdd => _buildQuickAddFields(
                            context,
                          ),
                        },
                        if (_error != null) ...[
                          SizedBox(height: sizes.halfSpacing),
                          AppCallout(
                            key: const ValueKey('edit-log-error'),
                            tone: AppCalloutTone.danger,
                            icon: Icons.error_outline,
                            message: _error!,
                          ),
                        ],
                        SizedBox(height: sizes.inputSpacing),
                        AppElevatedButton(
                          key: const ValueKey('edit-log-save-btn'),
                          isLoading: _isSubmitting,
                          onPressed: _submit,
                          label: 'Save Changes',
                          icon: Icons.check,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
