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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/repositories/foods/inputs/food_input.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_modal.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import './food_form_widget.dart';

class EditFoodModal extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final FoodDto food;

  const EditFoodModal({super.key, required this.sizes, required this.food});

  @override
  State<EditFoodModal> createState() => _EditFoodModalState();
}

class _EditFoodModalState extends State<EditFoodModal> {
  bool _isSubmitting = false;
  String? _submitError;

  Future<void> _submit(int foodId, FoodInput input) async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    final cubit = context.read<FoodCubit>();
    try {
      final success = await cubit.updateFood(foodId, input);
      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _submitError =
              cubit.state.error?.description ?? 'Failed to update food';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        sizes: widget.sizes,
        title: 'Edit Food',
        icon: Icons.lunch_dining_outlined,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_submitError != null) ...[
              Text(
                _submitError!,
                key: const ValueKey('edit-food-submit-error'),
                style: TextStyle(
                  fontSize: widget.sizes.smallFontSize,
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: widget.sizes.spacing),
            ],
            BlocBuilder<FoodCubit, FoodState>(
              builder: (context, state) {
                final currentFood = state.selectedFood?.id == widget.food.id
                    ? state.selectedFood!
                    : widget.food;

                return FoodFormWidget(
                  sizes: widget.sizes,
                  initialFood: currentFood,
                  isLoading: _isSubmitting || state.isLoading,
                  onSubmit: (input) => _submit(currentFood.id, input),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
