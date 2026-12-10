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
import '../../../../data/repositories/macros/inputs/week_macro_goal_input.dart';
import '../../../core/design_system/design_system.dart';
import '../../utils/macro_goal_form_defaults.dart';
import '../../view_models/macro_tracking_cubit.dart';
import './macro_goal_form.dart';

class MacroGoalFormModal extends StatefulWidget {
  final MacroGoalDto? existingGoal;
  final MacroGoalFormDefaults? defaults;

  const MacroGoalFormModal({super.key, this.existingGoal, this.defaults});

  @override
  State<MacroGoalFormModal> createState() => _MacroGoalFormModalState();
}

class _MacroGoalFormModalState extends State<MacroGoalFormModal> {
  bool _isSubmitting = false;
  bool _savedPendingRefresh = false;
  String? _submitError;

  Future<void> _handleSubmit(WeekMacroGoalInput input) async {
    if (_isSubmitting || _savedPendingRefresh) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final cubit = context.read<MacroTrackingCubit>();
    final existingGoal = widget.existingGoal;
    final MacroGoalSaveStatus status;
    try {
      status = existingGoal != null
          ? await cubit.updateMacroGoal(existingGoal.id, input)
          : await cubit.createMacroGoal(input);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) return;
    switch (status) {
      case MacroGoalSaveStatus.saved:
        Navigator.of(context).pop();
      case MacroGoalSaveStatus.savedRefreshFailed:
        setState(() {
          _savedPendingRefresh = true;
          _submitError =
              'Macro goal saved, but failed to refresh goals: '
              '${cubit.state.error?.description ?? 'Unknown error'}';
        });
      case MacroGoalSaveStatus.failed:
        setState(() {
          _submitError =
              cubit.state.error?.description ?? 'Failed to save macro goal';
        });
    }
  }

  Future<void> _handleReload() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final cubit = context.read<MacroTrackingCubit>();
    final bool refreshed;
    try {
      refreshed = await cubit.refreshMacroGoals();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) return;
    if (refreshed) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _submitError =
          'Macro goal saved, but failed to refresh goals: '
          '${cubit.state.error?.description ?? 'Unknown error'}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final recommendedNote = !_savedPendingRefresh && widget.existingGoal == null
        ? widget.defaults?.recommendedNote
        : null;

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        title: widget.existingGoal != null
            ? 'Edit Macro Goal'
            : 'Create Macro Goal',
        icon: Icons.pie_chart_outline,
        closeButtonKey: const ValueKey('macro-goal-modal-close-btn'),
        canClose: !_isSubmitting,
        maxWidth: sizes.modalMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (recommendedNote != null) ...[
              Text(
                recommendedNote,
                key: const ValueKey('macro-goal-recommended-note'),
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textSubtle,
                ),
              ),
              SizedBox(height: sizes.halfSpacing),
            ],
            if (_submitError != null) ...[
              Text(
                _submitError!,
                key: const ValueKey('macro-goal-submit-error'),
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: sizes.spacing),
            ],
            if (_savedPendingRefresh)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: sizes.spacing,
                runSpacing: sizes.halfSpacing,
                children: [
                  AppTextButton(
                    key: const ValueKey('macro-goal-reload-close-btn'),
                    isLoading: _isSubmitting,
                    isSecondary: true,
                    onPressed: () => Navigator.of(context).pop(),
                    label: 'Close',
                    icon: Icons.close,
                  ),
                  AppElevatedButton(
                    key: const ValueKey('macro-goal-reload-button'),
                    isLoading: _isSubmitting,
                    onPressed: _handleReload,
                    label: 'Reload',
                    icon: Icons.refresh,
                  ),
                ],
              )
            else
              MacroGoalForm(
                existingGoal: widget.existingGoal,
                defaults: widget.defaults,
                isLoading: _isSubmitting,
                onSubmit: _handleSubmit,
              ),
          ],
        ),
      ),
    );
  }
}
