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

import '../../../data/repositories/foods/inputs/food_input.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/food_cubit.dart';
import '../view_models/states/food_state.dart';
import './food_form_widget.dart';

class CreateFoodModal extends StatefulWidget {
  const CreateFoodModal({super.key});

  @override
  State<CreateFoodModal> createState() => _CreateFoodModalState();
}

class _CreateFoodModalState extends State<CreateFoodModal> {
  bool _isSubmitting = false;
  String? _submitError;

  Future<void> _submit(FoodInput input) async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    final cubit = context.read<FoodCubit>();
    try {
      final success = await cubit.createFood(input);
      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _submitError =
              cubit.state.error?.description ?? 'Failed to create food';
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
    final sizes = context.appSizes;
    final colors = context.appColors;

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        title: 'Create Food',
        icon: Icons.lunch_dining_outlined,
        canClose: !_isSubmitting,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_submitError != null) ...[
              Text(
                _submitError!,
                key: const ValueKey('create-food-submit-error'),
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: sizes.spacing),
            ],
            BlocBuilder<FoodCubit, FoodState>(
              builder: (context, state) => FoodFormWidget(
                isLoading: _isSubmitting || state.isLoading,
                onSubmit: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
