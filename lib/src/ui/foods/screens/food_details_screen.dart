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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import '../widgets/food_details_widget.dart';
import 'food_edit_screen.dart';

class FoodDetailsScreen extends StatefulWidget {
  static const name = 'food_details';

  final int foodId;

  const FoodDetailsScreen({super.key, required this.foodId});

  static String location(int foodId) =>
      Routes.foodDetails.name.replaceFirst(':id', foodId.toString());

  @override
  State<FoodDetailsScreen> createState() => _FoodDetailsScreenState();
}

class _FoodDetailsScreenState extends State<FoodDetailsScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    context.read<FoodCubit>().getFood(widget.foodId);
  }

  @override
  void didUpdateWidget(covariant FoodDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foodId != widget.foodId) {
      context.read<FoodCubit>().getFood(widget.foodId);
    }
  }

  Future<void> _openEdit(FoodDto food) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push(
        Routes.foodEdit.name.replaceFirst(':id', food.id.toString()),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FoodEditScreen.edit(foodId: food.id),
        ),
      );
    }
  }

  Future<void> _duplicateFood(FoodDto food) async {
    final cubit = context.read<FoodCubit>();
    final duplicated = await showDuplicateEntityModal<FoodDto>(
      context: context,
      title: 'Duplicate Food',
      originalName: food.name,
      onDuplicate: (name) => cubit.duplicateFood(food.id, name: name),
    );
    if (duplicated == null || !mounted) return;
    AppSnackBar.showSuccess(context, 'Duplicated as "${duplicated.name}"');
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.pushReplacement(FoodDetailsScreen.location(duplicated.id));
    }
  }

  void _deleteFood(FoodDto food) {
    showAppConfirmationDialog(
      context: context,
      title: 'Delete ${food.name}',
      icon: Icons.delete,
      isDestructive: true,
      content: 'Are you sure you want to delete this food item? This action cannot be undone.',
      onConfirm: () async {
        if (_isDeleting) return;
        setState(() => _isDeleting = true);
        final cubit = context.read<FoodCubit>();
        final deleted = await cubit.deleteFood(food.id);
        if (!mounted) return;
        setState(() => _isDeleting = false);
        if (!deleted) return;
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          if (router.canPop()) {
            router.pop();
          } else {
            router.go(Routes.foods.name);
          }
        } else {
          Navigator.of(context).pop();
        }
        AppSnackBar.showSuccess(context, 'Food deleted successfully');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<FoodCubit, FoodState>(
      listenWhen: (previous, current) =>
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          previous.error != current.error &&
          current.error != null,
      listener: (context, state) {
        if (state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      builder: (context, state) {
        final isMatchingSelected = state.selectedFood?.id == widget.foodId;
        if (state.isLoading && !isMatchingSelected) {
          return AppScaffold(
            title: 'Food Details',
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        final food = isMatchingSelected ? state.selectedFood : null;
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
                AppOutlinedButton(
                  key: const ValueKey('food-duplicate-button'),
                  label: 'Duplicate',
                  icon: Icons.copy,
                  fullWidth: true,
                  isLoading: state.isLoading || _isDeleting,
                  onPressed: () => _duplicateFood(food),
                ),
                SizedBox(height: sizes.spacing),
                if (!isUserAuthored)
                  const AppCallout(
                    icon: Icons.lock_outline,
                    tone: AppCalloutTone.info,
                    message: 'This is a system-provided food. It cannot be edited or deleted.',
                  )
                else
                  AppMutationButtons(
                    horizontalPadding: 0,
                    isLoading: state.isLoading || _isDeleting,
                    onEdit: () => _openEdit(food),
                    onDelete: () => _deleteFood(food),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
