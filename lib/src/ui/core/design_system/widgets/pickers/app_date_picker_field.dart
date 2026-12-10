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

import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import '../inputs/app_text_form_field.dart';

class AppDatePickerField extends StatelessWidget {
  final String labelText;
  final String displayValue;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime>? onDateSelected;
  final String? Function(String?)? validator;
  final IconData prefixIcon;
  final bool enabled;
  final bool isLoading;
  final bool filled;
  final TextEditingController? controller;

  const AppDatePickerField({
    super.key,
    required this.labelText,
    required this.displayValue,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.onDateSelected,
    this.validator,
    this.prefixIcon = Icons.calendar_today,
    this.enabled = true,
    this.isLoading = false,
    this.filled = false,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppTextFormField(
      key: controller == null ? ValueKey('$labelText:$displayValue') : null,
      controller: controller,
      initialValue: controller == null ? displayValue : null,
      labelText: labelText,
      readOnly: true,
      enabled: enabled,
      isLoading: isLoading,
      filled: filled,
      prefixIcon: Icon(prefixIcon, size: sizes.iconSm),
      validator: validator,
      onTap: enabled && !isLoading && onDateSelected != null
          ? () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: initialDate,
                firstDate: firstDate,
                lastDate: lastDate,
              );
              if (!context.mounted) return;
              if (picked != null) {
                onDateSelected!(picked);
              }
            }
          : null,
    );
  }
}
