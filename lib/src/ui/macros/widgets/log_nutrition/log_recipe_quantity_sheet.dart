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

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../recipe_servings_fields.dart';
import 'logged_session_items_sheet.dart';

/// Bottom sheet for selecting recipe servings with a live macro preview before
/// logging it to the nutrition tracker.
class LogRecipeQuantitySheet extends StatefulWidget {
  final RecipeDto recipe;
  final MealType mealType;
  final DateTime logDateTime;

  const LogRecipeQuantitySheet({
    super.key,
    required this.recipe,
    required this.mealType,
    required this.logDateTime,
  });

  /// Shows [LogRecipeQuantitySheet] and returns the logged [SessionLoggedItem]
  /// when saved.
  static Future<SessionLoggedItem?> show(
    BuildContext context, {
    required RecipeDto recipe,
    required MealType mealType,
    required DateTime logDateTime,
  }) {
    return showAppBottomSheet<SessionLoggedItem>(
      context: context,
      enableDrag: false,
      builder: (_) => LogRecipeQuantitySheet(
        recipe: recipe,
        mealType: mealType,
        logDateTime: logDateTime,
      ),
    );
  }

  @override
  State<LogRecipeQuantitySheet> createState() => _LogRecipeQuantitySheetState();
}

class _LogRecipeQuantitySheetState extends State<LogRecipeQuantitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _servingsController;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _servingsController = TextEditingController(text: '1')
      ..addListener(_clearErrorIfNeeded);
  }

  @override
  void dispose() {
    _servingsController.dispose();
    super.dispose();
  }

  void _clearErrorIfNeeded() {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final servings = int.parse(_servingsController.text.trim());
    final cubit = context.read<MacroTrackingCubit>();
    final preview = calculateRecipeMacroPreview(
      recipe: widget.recipe,
      servingsText: _servingsController.text,
    );

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    MealLogDto? savedMeal;
    final success = await cubit.logRecipe(
      mealType: widget.mealType,
      recipeId: widget.recipe.id,
      servings: servings,
      logTime: widget.logDateTime,
      onSaved: (meal) => savedMeal = meal,
    );
    if (!mounted) return;

    if (success) {
      final created = savedMeal?.items.lastOrNull;
      final quantityLabel = '$servings serving${servings == 1 ? '' : 's'}';
      Navigator.of(context).pop(
        SessionLoggedItem(
          itemId: created?.id,
          name: widget.recipe.name,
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
          'Could not log recipe. Please try again.';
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
          title: widget.recipe.name,
          showCloseButton: !_isSubmitting,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RecipeServingsFields(
                    recipe: widget.recipe,
                    servingsController: _servingsController,
                    isLoading: _isSubmitting,
                    servingsInputKey: const ValueKey(
                      'log-recipe-servings-input',
                    ),
                    previewKey: const ValueKey('log-recipe-macro-preview'),
                  ),
                  if (_error != null) ...[
                    SizedBox(height: sizes.halfSpacing),
                    AppCallout(
                      key: const ValueKey('log-recipe-error'),
                      tone: AppCalloutTone.danger,
                      icon: Icons.error_outline,
                      message: _error!,
                    ),
                  ],
                  SizedBox(height: sizes.inputSpacing),
                  AppElevatedButton(
                    key: const ValueKey('log-recipe-confirm-btn'),
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                    label: 'Log Recipe',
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
