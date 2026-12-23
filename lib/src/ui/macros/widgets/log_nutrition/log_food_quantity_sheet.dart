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
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../food_quantity_fields.dart';
import 'logged_session_items_sheet.dart';

/// Bottom sheet for selecting a food portion/amount with a live macro preview
/// before logging it to the nutrition tracker.
class LogFoodQuantitySheet extends StatefulWidget {
  final FoodDto food;
  final MealType mealType;
  final DateTime logDateTime;

  const LogFoodQuantitySheet({
    super.key,
    required this.food,
    required this.mealType,
    required this.logDateTime,
  });

  /// Shows [LogFoodQuantitySheet] and returns the logged [SessionLoggedItem]
  /// when saved.
  static Future<SessionLoggedItem?> show(
    BuildContext context, {
    required FoodDto food,
    required MealType mealType,
    required DateTime logDateTime,
  }) {
    return showAppBottomSheet<SessionLoggedItem>(
      context: context,
      enableDrag: false,
      builder: (_) => LogFoodQuantitySheet(
        food: food,
        mealType: mealType,
        logDateTime: logDateTime,
      ),
    );
  }

  @override
  State<LogFoodQuantitySheet> createState() => _LogFoodQuantitySheetState();
}

class _LogFoodQuantitySheetState extends State<LogFoodQuantitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  int? _selectedPortionId;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: '100')
      ..addListener(_clearErrorIfNeeded);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _clearErrorIfNeeded() {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  void _onPortionChanged(int? val) {
    final previousPortionId = _selectedPortionId;
    setState(() {
      _selectedPortionId = val;
      final trimmed = _amountController.text.trim();
      if (previousPortionId == null && val != null && trimmed == '100') {
        _amountController.text = '1';
      } else if (previousPortionId != null && val == null && trimmed == '1') {
        _amountController.text = '100';
      }
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = int.parse(_amountController.text.trim());
    final cubit = context.read<MacroTrackingCubit>();
    final preview = calculateFoodMacroPreview(
      food: widget.food,
      amountText: _amountController.text,
      portionId: _selectedPortionId,
    );
    final portion = findFoodPortion(widget.food, _selectedPortionId);

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    MealLogDto? savedMeal;
    final success = await cubit.logFoodItem(
      mealType: widget.mealType,
      foodId: widget.food.id,
      amount: amount,
      portionId: _selectedPortionId,
      logTime: widget.logDateTime,
      onSaved: (meal) => savedMeal = meal,
    );
    if (!mounted) return;

    if (success) {
      final created = savedMeal?.items.lastOrNull;
      final quantityLabel = portion != null
          ? '$amount × ${portion.portionName}'
          : '${amount}g';
      Navigator.of(context).pop(
        SessionLoggedItem(
          itemId: created?.id,
          name: widget.food.name,
          quantityLabel: quantityLabel,
          calories: created?.loggedCalories ?? preview?.calories ?? 0,
          protein: created?.loggedProtein ?? preview?.protein ?? 0,
          carbs: created?.loggedCarbs ?? preview?.carbs ?? 0,
          fat: created?.loggedFat ?? preview?.fat ?? 0,
          logTime: widget.logDateTime,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = false;
      _error =
          cubit.state.error?.description ??
          'Could not log food. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !_isSubmitting,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: AppBottomSheet(
          title: widget.food.name,
          showCloseButton: !_isSubmitting,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FoodQuantityFields(
                    food: widget.food,
                    amountController: _amountController,
                    selectedPortionId: _selectedPortionId,
                    onPortionChanged: _onPortionChanged,
                    isLoading: _isSubmitting,
                    portionDropdownKey: const ValueKey(
                      'log-food-portion-dropdown',
                    ),
                    amountInputKey: const ValueKey('log-food-amount-input'),
                    previewKey: const ValueKey('log-food-macro-preview'),
                  ),
                  if (_error != null) ...[
                    SizedBox(height: sizes.halfSpacing),
                    AppCallout(
                      key: const ValueKey('log-food-error'),
                      tone: AppCalloutTone.danger,
                      icon: Icons.error_outline,
                      message: _error!,
                    ),
                  ],
                  SizedBox(height: sizes.inputSpacing),
                  AppElevatedButton(
                    key: const ValueKey('log-food-confirm-btn'),
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                    label: 'Log Food',
                    icon: Icons.add,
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
