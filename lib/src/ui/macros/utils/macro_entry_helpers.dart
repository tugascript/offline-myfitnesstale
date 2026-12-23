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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../core/utils/converters.dart';

/// Calculated nutrition totals for live preview callouts in log and edit sheets.
final class MacroPreviewData {
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final String detail;

  const MacroPreviewData({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.detail,
  });
}

FoodPortionDto? findFoodPortion(FoodDto food, int? portionId) {
  if (portionId == null) return null;
  for (final portion in food.portions) {
    if (portion.id == portionId) return portion;
  }
  return null;
}

MacroPreviewData? calculateFoodMacroPreview({
  required FoodDto food,
  required String amountText,
  required int? portionId,
}) {
  final amount = int.tryParse(amountText.trim());
  if (amount == null || amount <= 0) return null;

  final portion = findFoodPortion(food, portionId);
  final effectiveGrams = portion != null
      ? (amount * portion.gramWeight).toDouble()
      : amount.toDouble();
  final scale = food.servingSizeBaseGrams > 0
      ? effectiveGrams / food.servingSizeBaseGrams
      : 1.0;

  return MacroPreviewData(
    calories: (food.caloriesBase * scale).round(),
    protein: (food.proteinBase * scale).round(),
    carbs: (food.carbsBase * scale).round(),
    fat: (food.fatBase * scale).round(),
    detail: '${effectiveGrams.round()} g total',
  );
}

MacroPreviewData? calculateRecipeMacroPreview({
  required RecipeDto recipe,
  required String servingsText,
}) {
  final servings = int.tryParse(servingsText.trim());
  if (servings == null || servings <= 0) return null;

  return MacroPreviewData(
    calories: recipe.servingCalories * servings,
    protein: recipe.servingProtein * servings,
    carbs: recipe.servingCarbs * servings,
    fat: recipe.servingFat * servings,
    detail: '$servings serving${servings == 1 ? '' : 's'}',
  );
}

/// Computes the string value for an auto-calculated calories field, returning
/// `''` if any macro input is invalid or negative.
String computeAutoCaloriesText({
  required String proteinText,
  required String carbsText,
  required String fatText,
}) {
  final protein = int.tryParse(proteinText.trim());
  final carbs = int.tryParse(carbsText.trim());
  final fat = int.tryParse(fatText.trim());
  if (protein == null ||
      carbs == null ||
      fat == null ||
      protein < 0 ||
      carbs < 0 ||
      fat < 0) {
    return '';
  }
  return Converters.macrosToCalories(
    protein: protein,
    carbs: carbs,
    fats: fat,
  ).toString();
}

String? validatePositiveWholeNumber(String? value) {
  final number = int.tryParse((value ?? '').trim());
  if (number == null || number <= 0) {
    return 'Enter a positive whole number';
  }
  return null;
}

String? validateNonNegativeWholeNumber(String? value) {
  final number = int.tryParse((value ?? '').trim());
  if (number == null || number < 0) {
    return 'Enter a non-negative whole number';
  }
  return null;
}
