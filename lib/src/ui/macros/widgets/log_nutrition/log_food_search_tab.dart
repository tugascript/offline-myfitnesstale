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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../routing/routes.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../foods/screens/food_edit_screen.dart';
import '../../../foods/view_models/food_cubit.dart';
import '../../../foods/view_models/states/food_state.dart';
import 'log_nutrition_search_list.dart';

/// Isolated live-search food picker tab for [LogNutritionScreen].
class LogFoodSearchTab extends StatefulWidget {
  final ValueChanged<FoodDto> onFoodSelected;
  final bool enabled;
  final SliverOverlapAbsorberHandle? overlapHandle;
  final Key? scrollStorageKey;

  const LogFoodSearchTab({
    super.key,
    required this.onFoodSelected,
    this.enabled = true,
    this.overlapHandle,
    this.scrollStorageKey,
  });

  @override
  State<LogFoodSearchTab> createState() => _LogFoodSearchTabState();
}

class _LogFoodSearchTabState extends State<LogFoodSearchTab> {
  FoodCategory? _selectedCategory;
  bool _isFavorite = false;
  int _filterVersion = 0;

  void _updateFilters({VoidCallback? mutate}) {
    setState(() {
      mutate?.call();
      _filterVersion++;
    });
  }

  Future<void> _openCreateFood(BuildContext context) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push(Routes.foodCreate.name);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const FoodEditScreen.create()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return BlocListener<FoodCubit, FoodState>(
      listenWhen: (previous, current) =>
          previous.selectedFood != current.selectedFood &&
          current.selectedFood != null,
      listener: (_, _) => _updateFilters(),
      child: LogNutritionSearchList<FoodDto>(
        searchHint: 'Search foods...',
        searchInputKey: const ValueKey('log-food-search-input'),
        entityName: 'foods',
        errorTitle: 'Could not load foods',
        emptyMessage: 'No foods found',
        filteredEmptyMessage: 'No matching foods found',
        createButtonLabel: 'Create Food',
        createButtonKey: const ValueKey('log-food-create-btn'),
        hasActiveFilters: _isFavorite || _selectedCategory != null,
        filterReloadVersion: _filterVersion,
        overlapHandle: widget.overlapHandle,
        scrollStorageKey: widget.scrollStorageKey,
        onCreateNew: _openCreateFood,
        fetchPage: (search, limit, offset) async {
          final result = await context.read<FoodCubit>().searchFoodsPage(
            search: search,
            category: _selectedCategory,
            isFavorite: _isFavorite,
            limit: limit,
            offset: offset,
          );
          return (
            items: result.page?.data,
            total: result.page?.total ?? 0,
            error: result.error,
          );
        },
        headerBuilder: (context, searchField) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            searchField,
            SizedBox(height: sizes.halfSpacing),
            Row(
              children: [
                FavoriteCheckbox(
                  key: const ValueKey('log-food-filter-favorites'),
                  value: _isFavorite,
                  tooltip: _isFavorite
                      ? 'Show all foods'
                      : 'Filter favorite foods',
                  onChanged: (value) =>
                      _updateFilters(mutate: () => _isFavorite = value),
                ),
                SizedBox(width: sizes.halfSpacing),
                Expanded(
                  child: AppDropdown<FoodCategory>(
                    key: const ValueKey('log-food-filter-category'),
                    filled: false,
                    value: _selectedCategory,
                    emptyLabel: 'All Categories',
                    items: FoodCategory.values,
                    labelBuilder: EnumDisplayNames.getFoodCategoryDisplayName,
                    onChanged: (value) =>
                        _updateFilters(mutate: () => _selectedCategory = value),
                  ),
                ),
              ],
            ),
          ],
        ),
        itemBuilder: (context, food) => AppCard.listItem(
          key: ValueKey('log-food-item-${food.id}'),
          onTap: widget.enabled ? () => widget.onFoodSelected(food) : null,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    food.name,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
                if (food.isFavorite) ...[
                  SizedBox(width: sizes.halfSpacing),
                  Icon(
                    Icons.favorite,
                    size: sizes.iconSm,
                    color: colors.danger,
                  ),
                ],
              ],
            ),
            SizedBox(height: sizes.quarterSpacing),
            Text(
              '${food.caloriesBase} kcal • P: ${food.proteinBase}g '
              'C: ${food.carbsBase}g F: ${food.fatBase}g'
              '${food.brand != null ? ' • ${food.brand}' : ''}',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
            Wrap(
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppBadge(
                  label: EnumDisplayNames.getFoodCategoryDisplayName(
                    food.category,
                  ),
                  color: colors.primary,
                  isCompact: true,
                ),
                Text(
                  'Per ${food.servingSizeBaseGrams}g',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textSubtle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
