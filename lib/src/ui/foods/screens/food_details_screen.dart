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

import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import '../widgets/edit_food_modal.dart';
import '../widgets/food_details_widget.dart';

class FoodDetailsScreen extends StatefulWidget {
  static const name = 'food_details';

  final int foodId;

  const FoodDetailsScreen({super.key, required this.foodId});

  @override
  State<FoodDetailsScreen> createState() => _FoodDetailsScreenState();
}

class _FoodDetailsScreenState extends State<FoodDetailsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<FoodCubit>().getFood(widget.foodId);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<FoodCubit, FoodState>(
      listenWhen: (previous, current) =>
          previous.error != current.error && current.error != null,
      listener: (context, state) {
        if (!state.isLoading && state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      builder: (context, state) {
        if (state.isLoading && state.selectedFood == null) {
          return AppScaffold(
            title: 'Food Details',
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        final food = state.selectedFood;
        if (food == null) {
          return AppEntityErrorScreen(
            entityName: 'Food',
            title: 'Food Not Found',
            errorDescription: state.error?.description ?? 'Food not found',
          );
        }

        final isUserAuthored = food.createdBy == CreatedBy.user;

        return AppScaffold(
          title: food.name,
          isEntity: true,
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: ListView(
              children: [
                FoodDetailsWidget(
                  food: food,
                  onToggleFavorite: () =>
                      context.read<FoodCubit>().toggleFavorite(food.id),
                ),
                // Screen check: Machine-authored vs User-authored
                if (!isUserAuthored)
                  const AppCallout(
                    icon: Icons.lock_outline,
                    tone: AppCalloutTone.info,
                    message: 'This is a system-provided food. It cannot be edited or deleted.',
                  )
                else
                  AppMutationButtons(
                    isLoading: state.isLoading,
                    onEdit: () {
                      showAppModal<void>(
                        context: context,
                        builder: (context) => EditFoodModal(food: food),
                      );
                    },
                    onDelete: () {
                      showAppConfirmationDialog(
                        context: context,
                        title: 'Delete ${food.name}',
                        icon: Icons.delete,
                        isDestructive: true,
                        content: 'Are you sure you want to delete this food item? This action cannot be undone.',
                        onConfirm: () {
                          context.read<FoodCubit>().deleteFood(food.id);
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(Routes.foods.name);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
