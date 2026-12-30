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

import '../../../data/repositories/core/editor_draft_repository.dart';
import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import '../widgets/food_list_item_widget.dart';
import '../widgets/food_search_form.dart';
import 'food_edit_screen.dart';

class FoodsScreen extends StatefulWidget {
  static const name = 'foods';

  const FoodsScreen({super.key});

  @override
  State<FoodsScreen> createState() => _FoodsScreenState();
}

class _FoodsScreenState extends State<FoodsScreen> {
  final ScrollController _scrollController = ScrollController();
  int _draftListKey = 0;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<FoodCubit>();
    final cubitState = cubit.state;

    if (cubitState.foods.isEmpty && cubitState.pendingFoodsQuery == null) {
      final query = cubitState.effectiveFoodsQuery;
      cubit.getFoods(
        search: query.name.isEmpty ? null : query.name,
        category: query.category,
        isFavorite: query.isFavorite,
        limit: 30,
        offset: 0,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadMore() {
    final cubit = context.read<FoodCubit>();
    if (cubit.state.pendingFoodsQuery == null &&
        !cubit.state.isFoodsStale &&
        cubit.state.foodPagination.total > cubit.state.foods.length) {
      final pagination = cubit.state.foodPagination;
      cubit.getFoods(
        search: pagination.name.isEmpty ? null : pagination.name,
        category: pagination.category,
        isFavorite: pagination.isFavorite,
        offset: cubit.state.foods.length,
        limit: 30,
      );
    }
  }

  void _retrySearch() {
    final cubit = context.read<FoodCubit>();
    final query = cubit.state.effectiveFoodsQuery;
    cubit.getFoods(
      search: query.name.isEmpty ? null : query.name,
      category: query.category,
      isFavorite: query.isFavorite,
      limit: 30,
      offset: 0,
    );
    _scrollController.resetToTop();
  }

  Future<void> _openCreateFood({String? draftScope}) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final location = draftScope == null
          ? Routes.foodCreate.name
          : Uri(
              path: Routes.foodCreate.name,
              queryParameters: {'draftScope': draftScope},
            ).toString();
      await router.push(location);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FoodEditScreen.create(draftScope: draftScope),
        ),
      );
    }
    if (mounted) {
      setState(() => _draftListKey++);
    }
  }

  Future<void> _openDraft(UnpublishedDraftEntry entry) async {
    await _openCreateFood(draftScope: entry.scope);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Foods',
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<FoodCubit, FoodState>(
          buildWhen: (previous, current) =>
              previous.foods != current.foods ||
              previous.foodPagination != current.foodPagination ||
              previous.activeFoodsQuery != current.activeFoodsQuery ||
              previous.pendingFoodsQuery != current.pendingFoodsQuery ||
              previous.pendingFoodsLoadKind != current.pendingFoodsLoadKind ||
              previous.isFoodsStale != current.isFoodsStale,
          listenWhen: (previous, current) =>
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null,
          listener: (context, state) {
            if (state.error != null) {
              AppSnackBar.showError(
                context,
                'Error: ${state.error!.description}',
              );
            }
          },
          builder: (context, state) {
            final effectiveQuery = state.effectiveFoodsQuery;
            return Column(
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftListKey),
                  kinds: const ['food'],
                  onSelect: _openDraft,
                ),
                FoodSearchForm(
                  nameLabel: 'foods',
                  isLoading: false,
                  initialName: effectiveQuery.name,
                  initialCategory: effectiveQuery.category,
                  initialIsFavorite: effectiveQuery.isFavorite,
                  onSubmit:
                      ({
                        required String name,
                        required FoodCategory? category,
                        required bool isFavorite,
                      }) {
                        context.read<FoodCubit>().getFoods(
                          search: name.isEmpty ? null : name,
                          category: category,
                          isFavorite: isFavorite,
                          limit: 30,
                          offset: 0,
                        );
                        _scrollController.resetToTop();
                      },
                ),
                SizedBox(height: sizes.spacing),
                Expanded(
                  child: LiveSearchResultsFrame(
                    key: const ValueKey('foods-search-results-frame'),
                    isRefreshing: state.isRefreshingFoods,
                    isStale: state.isFoodsStale,
                    hasItems: state.foods.isNotEmpty,
                    onRetry: _retrySearch,
                    retryButtonKey: const ValueKey('foods-search-retry'),
                    child: AppPaginatedList<FoodDto>(
                      controller: _scrollController,
                      items: state.foods,
                      isLoading: state.isLoadingFoodsInitial,
                      isRefreshing: state.isRefreshingFoods,
                      isLoadingMore: state.isLoadingMoreFoods,
                      hasMore:
                          !state.isFoodsStale &&
                          state.foodPagination.total > state.foods.length,
                      onLoadMore: _loadMore,
                      padding: EdgeInsets.zero,
                      separatorSpacing: sizes.halfSpacing,
                      emptyState: AppEmptyState.list(
                        message: 'No foods found.',
                      ),
                      itemBuilder: (context, food, index) {
                        return FoodListItemWidget(
                          key: ValueKey('food-item-${food.id}'),
                          food: food,
                          onTap: () {
                            context.push(
                              Routes.foodDetails.name.replaceFirst(
                                ':id',
                                food.id.toString(),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('foods-add-fab'),
        tooltip: 'Add food',
        onPressed: _openCreateFood,
      ),
    );
  }
}
