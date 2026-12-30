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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../data/repositories/macros/inputs/quick_food_log_input.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/macro_tracking_cubit.dart';
import '../widgets/log_nutrition/log_food_quantity_sheet.dart';
import '../widgets/log_nutrition/log_food_search_tab.dart';
import '../widgets/log_nutrition/log_recipe_quantity_sheet.dart';
import '../widgets/log_nutrition/log_recipe_search_tab.dart';
import '../widgets/log_nutrition/logged_session_items_sheet.dart';
import '../widgets/quick_add_food_form.dart';

/// Full-screen multi-item nutrition logging workflow with isolated live search
/// for Foods and Recipes, portion/serving bottom sheets with live macro
/// previews, and a Quick Add form.
class LogNutritionScreen extends StatefulWidget {
  static const name = 'log_nutrition';

  final DateTime selectedDate;
  final TimeOfDay? initialTime;
  final MealType initialMealType;

  const LogNutritionScreen({
    super.key,
    required this.selectedDate,
    this.initialTime,
    this.initialMealType = MealType.snack,
  });

  @override
  State<LogNutritionScreen> createState() => _LogNutritionScreenState();
}

class _LogNutritionScreenState extends State<LogNutritionScreen>
    with SingleTickerProviderStateMixin {
  static final DateFormat _dateFormat = DateFormat('EEE, MMM d, yyyy');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  late final TabController _tabController;
  late DateTime _logDateTime;
  bool _isQuickAddDirty = false;
  bool _isSubmitting = false;
  bool _isDiscarding = false;
  final List<SessionLoggedItem> _sessionItems = [];

  int get _loggedCount => _sessionItems.length;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    final now = DateTime.now();
    _logDateTime = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
      widget.initialTime?.hour ?? now.hour,
      widget.initialTime?.minute ?? now.minute,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onTimeSelected(TimeOfDay time) {
    if (_isSubmitting || !mounted) return;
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

  void _popScreen() {
    if (!mounted) return;
    _messengerKey.currentState?.hideCurrentSnackBar();
    AppSnackBar.hideCurrent(context);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/');
      }
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _requestClose() async {
    if (!mounted || _isSubmitting || _isDiscarding) return;
    if (!_isQuickAddDirty) {
      _popScreen();
      return;
    }

    _isDiscarding = true;
    var shouldDiscard = false;
    try {
      await showAppConfirmationDialog(
        context: context,
        title: 'Discard changes?',
        icon: Icons.warning_amber_outlined,
        content: 'You have unsaved Quick Add input. Discard it and leave?',
        confirmLabel: 'Discard',
        isDestructive: true,
        onConfirm: () => shouldDiscard = true,
      );
    } finally {
      _isDiscarding = false;
    }

    if (shouldDiscard && mounted) {
      setState(() => _isQuickAddDirty = false);
      _popScreen();
    }
  }

  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  void _showLoggedSnackBar(String itemName) {
    final colors = context.appColors;
    AppSnackBar.showOnMessenger(
      _messengerKey.currentState,
      colors,
      'Logged $itemName',
      tone: AppSnackBarTone.success,
      showCloseIcon: true,
      persist: false,
      action: SnackBarAction(
        label: 'Finish',
        textColor: colors.onSuccess,
        onPressed: _requestClose,
      ),
    );
  }

  Future<void> _onFoodSelected(FoodDto food) async {
    if (_isSubmitting || !mounted) return;
    final loggedItem = await LogFoodQuantitySheet.show(
      context,
      food: food,
      mealType: widget.initialMealType,
      logDateTime: _logDateTime,
    );
    if (loggedItem != null && mounted) {
      setState(() => _sessionItems.add(loggedItem));
      _showLoggedSnackBar(food.name);
    }
  }

  Future<void> _onRecipeSelected(RecipeDto recipe) async {
    if (_isSubmitting || !mounted) return;
    final loggedItem = await LogRecipeQuantitySheet.show(
      context,
      recipe: recipe,
      mealType: widget.initialMealType,
      logDateTime: _logDateTime,
    );
    if (loggedItem != null && mounted) {
      setState(() => _sessionItems.add(loggedItem));
      _showLoggedSnackBar(recipe.name);
    }
  }

  Future<bool> _logQuickFood(QuickFoodLogInput input) async {
    if (_isSubmitting) return false;
    final cubit = context.read<MacroTrackingCubit>();
    setState(() => _isSubmitting = true);
    try {
      MealLogDto? savedMeal;
      final success = await cubit.logQuickFood(
        input,
        logTime: _logDateTime,
        mealType: widget.initialMealType,
        onSaved: (meal) => savedMeal = meal,
      );
      if (success && mounted) {
        final created = savedMeal?.items.lastOrNull;
        setState(
          () => _sessionItems.add(
            SessionLoggedItem(
              itemId: created?.id,
              name: input.name.trim(),
              quantityLabel: 'Quick add',
              calories: created?.loggedCalories ?? input.calories,
              protein: created?.loggedProtein ?? input.protein,
              carbs: created?.loggedCarbs ?? input.carbs,
              fat: created?.loggedFat ?? input.fat,
              logTime: _logDateTime,
            ),
          ),
        );
        _showLoggedSnackBar(input.name.trim());
      }
      return success;
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _openSessionItemsSheet() async {
    if (_isSubmitting || _sessionItems.isEmpty || !mounted) return;
    await LoggedSessionItemsSheet.show(
      context,
      items: List<SessionLoggedItem>.of(_sessionItems),
      onItemRemoved: (removed) {
        if (!mounted) return;
        setState(() => _sessionItems.remove(removed));
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        sizes.viewPadding,
        sizes.halfSpacing,
        sizes.viewPadding,
        sizes.halfSpacing,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _dateFormat.format(_logDateTime),
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  color: colors.textSubtle,
                ),
              ),
              if (_loggedCount > 0)
                _SessionCountBadge(
                  count: _loggedCount,
                  onTap: _isSubmitting ? null : _openSessionItemsSheet,
                ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          AppTimePickerField(
            key: const ValueKey('log-food-time-btn'),
            labelText: 'Time',
            displayValue: _timeFormat.format(_logDateTime),
            initialTime: TimeOfDay.fromDateTime(_logDateTime),
            isLoading: _isSubmitting,
            onTimeSelected: _onTimeSelected,
          ),
        ],
      ),
    );
  }

  double _tabBarHeight(BuildContext context) {
    final sizes = context.appSizes;
    return MediaQuery.textScalerOf(context).scale(sizes.fontSize) * 3 +
        sizes.spacing;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return PopScope(
      canPop: !_isSubmitting && !_isQuickAddDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _requestClose();
        }
      },
      // design-system-allow: route-scoped ScaffoldMessenger disposes snackbars on system back
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: AppScaffold(
          title: 'Log Nutrition',
          showBackButton: true,
          onBack: _requestClose,
          actions: [
            AppTextButton(
              key: const ValueKey('log-nutrition-done-btn'),
              label: 'Done',
              isDense: true,
              isLoading: _isSubmitting,
              onPressed: _requestClose,
            ),
          ],
          body: LayoutBuilder(
            builder: (context, constraints) {
              final colors = context.appColors;
              final tabHeight = _tabBarHeight(context);
              // TabBar preferredSize.height adds default indicatorWeight (2.0).
              final tabBarTotalHeight = tabHeight + 2.0 + 1.0;
              final canPinTabs =
                  constraints.maxHeight >= tabBarTotalHeight * 2.5;

              return NestedScrollView(
                headerSliverBuilder: (headerContext, _) => [
                  SliverToBoxAdapter(
                    child: Material(
                      color: colors.surface,
                      child: _buildHeader(headerContext),
                    ),
                  ),
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      headerContext,
                    ),
                    sliver: SliverPersistentHeader(
                      pinned: canPinTabs,
                      delegate: _PinnedTabBarDelegate(
                        height: tabBarTotalHeight,
                        tabHeight: tabHeight,
                        controller: _tabController,
                        isSubmitting: _isSubmitting,
                        surfaceColor: colors.surface,
                        primaryColor: colors.primary,
                        textSubtleColor: colors.textSubtle,
                        fontSize: sizes.fontSize,
                        quarterSpacing: sizes.quarterSpacing,
                      ),
                    ),
                  ),
                ],
                body: Builder(
                  builder: (bodyContext) {
                    final overlapHandle =
                        NestedScrollView.sliverOverlapAbsorberHandleFor(
                          bodyContext,
                        );
                    return TabBarView(
                      controller: _tabController,
                      physics: _isSubmitting
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      children: [
                        LogFoodSearchTab(
                          enabled: !_isSubmitting,
                          overlapHandle: overlapHandle,
                          scrollStorageKey: const PageStorageKey<String>(
                            'log-nutrition-food-scroll',
                          ),
                          onFoodSelected: _onFoodSelected,
                        ),
                        LogRecipeSearchTab(
                          enabled: !_isSubmitting,
                          overlapHandle: overlapHandle,
                          scrollStorageKey: const PageStorageKey<String>(
                            'log-nutrition-recipe-scroll',
                          ),
                          onRecipeSelected: _onRecipeSelected,
                        ),
                        CustomScrollView(
                          key: const PageStorageKey<String>(
                            'log-nutrition-quick-add-scroll',
                          ),
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverOverlapInjector(handle: overlapHandle),
                            SliverPadding(
                              padding: EdgeInsets.all(sizes.viewPadding),
                              sliver: SliverToBoxAdapter(
                                child: QuickAddFoodForm(
                                  resetOnSuccess: true,
                                  onSubmit: _logQuickFood,
                                  onDirtyChanged: (dirty) {
                                    if (_isQuickAddDirty != dirty && mounted) {
                                      setState(() => _isQuickAddDirty = dirty);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final double tabHeight;
  final TabController controller;
  final bool isSubmitting;
  final Color surfaceColor;
  final Color primaryColor;
  final Color textSubtleColor;
  final double fontSize;
  final double quarterSpacing;

  const _PinnedTabBarDelegate({
    required this.height,
    required this.tabHeight,
    required this.controller,
    required this.isSubmitting,
    required this.surfaceColor,
    required this.primaryColor,
    required this.textSubtleColor,
    required this.fontSize,
    required this.quarterSpacing,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: surfaceColor,
      child: IgnorePointer(
        ignoring: isSubmitting,
        child: Column(
          children: [
            Expanded(
              child: TabBar(
                controller: controller,
                isScrollable: false,
                tabAlignment: TabAlignment.fill,
                padding: EdgeInsets.zero,
                labelColor: primaryColor,
                unselectedLabelColor: textSubtleColor,
                labelPadding: EdgeInsets.symmetric(horizontal: quarterSpacing),
                labelStyle: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  height: 1,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  height: 1,
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: UnderlineTabIndicator(
                  borderSide: BorderSide(
                    color: primaryColor,
                    width: quarterSpacing,
                  ),
                  borderRadius: BorderRadius.zero,
                  insets: EdgeInsets.zero,
                ),
                dividerHeight: 0,
                tabs: [
                  for (final label in ['Food', 'Recipe', 'Quick Add'])
                    Tab(
                      height: tabHeight,
                      child: Text(label, textAlign: TextAlign.center),
                    ),
                ],
              ),
            ),
            const AppDivider(height: 1),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedTabBarDelegate oldDelegate) {
    return height != oldDelegate.height ||
        tabHeight != oldDelegate.tabHeight ||
        controller != oldDelegate.controller ||
        isSubmitting != oldDelegate.isSubmitting ||
        surfaceColor != oldDelegate.surfaceColor ||
        primaryColor != oldDelegate.primaryColor ||
        textSubtleColor != oldDelegate.textSubtleColor ||
        fontSize != oldDelegate.fontSize ||
        quarterSpacing != oldDelegate.quarterSpacing;
  }
}

class _SessionCountBadge extends StatelessWidget {
  final int count;
  final VoidCallback? onTap;

  const _SessionCountBadge({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Semantics(
      button: true,
      label: 'View $count logged items',
      child: InkWell(
        key: const ValueKey('log-nutrition-session-count'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: sizes.minTapTarget),
          child: Align(
            widthFactor: 1,
            alignment: Alignment.center,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.halfPadding,
                vertical: sizes.quarterPadding,
              ),
              decoration: BoxDecoration(
                color: colors.success.withValues(alpha: 0.14),
                border: Border.all(color: colors.success, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: sizes.iconSm,
                    color: colors.success,
                  ),
                  SizedBox(width: sizes.quarterSpacing),
                  Text(
                    '$count logged',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.success,
                    ),
                  ),
                  Icon(
                    Icons.expand_more,
                    size: sizes.iconSm,
                    color: colors.success,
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
