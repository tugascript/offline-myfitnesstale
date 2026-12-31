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

import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../workout_search/workout_plan_workout_search_modal.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_editor_rules.dart';
import './workout_plan_workout_row_editor.dart';

class WorkoutPlanDayEditor extends StatefulWidget {
  final bool advanced;
  final bool isLoading;
  final WorkoutPlanDayEditorData day;
  final ValueChanged<WorkoutPlanDayEditorData> onChanged;

  const WorkoutPlanDayEditor({
    super.key,
    this.advanced = true,
    required this.isLoading,
    required this.day,
    required this.onChanged,
  });

  @override
  State<WorkoutPlanDayEditor> createState() => _WorkoutPlanDayEditorState();
}

class _WorkoutPlanDayEditorState extends State<WorkoutPlanDayEditor> {
  late WorkoutPlanDayEditorData _workingDay;
  VoidCallback? _dismissUndoSnackBar;

  bool get _canAddWorkout =>
      !_workingDay.isRestDay &&
      _workingDay.workouts.length < maxWorkoutsPerPlanDay;

  @override
  void initState() {
    super.initState();
    _workingDay = widget.day;
  }

  @override
  void dispose() {
    _dismissUndoSnackBar?.call();
    _dismissUndoSnackBar = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanDayEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.day, widget.day)) {
      _workingDay = widget.day;
    }
  }

  void _emitDayChange(WorkoutPlanDayEditorData next) {
    _workingDay = next;
    widget.onChanged(next);
  }

  Future<void> _handleRestDayChanged(BuildContext context, bool value) async {
    if (value && _workingDay.workouts.any((w) => w.workoutId != null)) {
      final yes = await showAppConfirmationDialog(
        context: context,
        title: 'Make this a rest day?',
        content: 'This removes all workouts on this day.',
        confirmLabel: 'Make Rest Day',
        isDestructive: true,
      );
      if (yes != true || !context.mounted) return;
    }
    _emitDayChange(
      _workingDay.copyWith(
        isRestDay: value,
        isOptional: value ? false : _workingDay.isOptional,
        workouts: value ? const [] : _workingDay.workouts,
      ),
    );
  }

  Future<void> _openAddWorkoutPicker(BuildContext context) async {
    if (widget.isLoading || !_canAddWorkout) return;

    final selected = await showAppModal<WorkoutDto>(
      context: context,
      builder: (dialogContext) {
        return WorkoutPlanWorkoutSearchModal(
          isLoading: widget.isLoading,
          onWorkoutSelected: (workoutDto) {
            Navigator.of(dialogContext).pop(workoutDto);
          },
        );
      },
    );

    if (!mounted || selected == null || !_canAddWorkout) return;

    _emitDayChange(
      _workingDay.copyWith(
        workouts: [
          ..._workingDay.workouts,
          WorkoutPlanWorkoutEditorData(
            workoutId: selected.id,
            workoutName: selected.name,
            isCardio: selected.isCardio,
            isOptional: _workingDay.isOptional,
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmAndRemoveWorkout(
    WorkoutPlanWorkoutEditorData entry,
  ) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete workout?',
      content: 'Remove this workout from this day?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return false;

    final removedIndex = _workingDay.workouts.indexWhere(
      (w) => w.internalId == entry.internalId,
    );
    final restoreLimit = _workingDay.workouts.length > maxWorkoutsPerPlanDay
        ? _workingDay.workouts.length
        : maxWorkoutsPerPlanDay;
    _dismissUndoSnackBar = AppSnackBar.showInfo(
      context,
      'Workout removed',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          _dismissUndoSnackBar = null;
          if (!mounted ||
              _workingDay.isRestDay ||
              _workingDay.workouts.length >= restoreLimit ||
              _workingDay.workouts.any(
                (w) => w.internalId == entry.internalId,
              )) {
            return;
          }
          final restored = entry.copy()
            ..isOptional = WorkoutPlanScheduleUtils.effectiveOptional(
              isDayOptional: _workingDay.isOptional,
              isWorkoutOptional: entry.isOptional,
            );
          final nextWorkouts = List<WorkoutPlanWorkoutEditorData>.of(
            _workingDay.workouts,
          );
          final insertIndex = removedIndex < 0
              ? nextWorkouts.length
              : removedIndex.clamp(0, nextWorkouts.length);
          nextWorkouts.insert(insertIndex, restored);
          _emitDayChange(_workingDay.copyWith(workouts: nextWorkouts));
        },
      ),
    );
    return true;
  }

  Widget _buildWorkoutItem(WorkoutPlanWorkoutEditorData item) {
    final effectiveOptional = WorkoutPlanScheduleUtils.effectiveOptional(
      isDayOptional: _workingDay.isOptional,
      isWorkoutOptional: item.isOptional,
    );
    final timeLabel = item.timeOfDay != null
        ? EnumDisplayNames.getTimeOfDayDisplayName(item.timeOfDay!)
        : 'Anytime';

    return EditorItem<WorkoutPlanWorkoutEditorData>(
      title: item.workoutName ?? 'Select workout',
      trailingBadge: effectiveOptional
          ? const OptionalBadge(isCompact: true)
          : null,
      summary: timeLabel,
      isMuted: item.workoutId == null,
      error: item.workoutId == null ? 'Choose a workout' : null,
      style: EditorFormStyle.sheet,
      guardSheetDismiss: true,
      canSubmit: (w) => w.workoutId != null,
      copy: () => item.copy(),
      form: (_, current, replace) => WorkoutPlanWorkoutRowEditor(
        advanced: true,
        isLoading: widget.isLoading,
        isDayOptional: _workingDay.isOptional,
        workout: current,
        onChanged: replace,
      ),
      commit: (updated) {
        final idx = _workingDay.workouts.indexWhere(
          (w) => w.internalId == item.internalId,
        );
        if (idx == -1) return;
        final next = List<WorkoutPlanWorkoutEditorData>.of(
          _workingDay.workouts,
        );
        next[idx] = updated;
        _emitDayChange(_workingDay.copyWith(workouts: next));
      },
    );
  }

  Widget _buildWorkoutsSection(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    if (!widget.advanced) {
      return AppCard(
        fullWidth: true,
        borderColor: colors.borderSubtle,
        child: WorkoutPlanWorkoutRowEditor(
          advanced: false,
          isLoading: widget.isLoading,
          isDayOptional: _workingDay.isOptional,
          workout:
              _workingDay.workouts.firstOrNull ??
              WorkoutPlanWorkoutEditorData(isOptional: _workingDay.isOptional),
          onChanged: (updatedWorkout) =>
              _emitDayChange(_workingDay.copyWith(workouts: [updatedWorkout])),
        ),
      );
    }

    final workoutCount = _workingDay.workouts.length;
    return AppFormSection(
      wrapInCard: false,
      title: 'Workouts',
      icon: Icons.fitness_center,
      trailing: AppBadge(
        label: '$workoutCount/$maxWorkoutsPerPlanDay',
        color: workoutCount > maxWorkoutsPerPlanDay
            ? colors.danger
            : colors.textSubtle,
        isCompact: true,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_workingDay.workouts.isEmpty) ...[
            AppCard(
              fullWidth: true,
              borderColor: colors.borderSubtle,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No workouts scheduled yet',
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                  SizedBox(height: sizes.quarterSpacing),
                  Text(
                    'Tap "Add Workout" below to schedule a workout.',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      color: colors.textSubtle,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          AppDynamicListInput<WorkoutPlanWorkoutEditorData>(
            filled: true,
            cardWrapped: true,
            itemBorderColor: (item) =>
                item.workoutId == null ? colors.danger : colors.borderSubtle,
            itemAccentColor: (item) =>
                item.workoutId == null ? colors.danger : null,
            items: _workingDay.workouts,
            isLoading: widget.isLoading,
            addLabel: 'Add Workout',
            keyBuilder: (item) => ValueKey(item.internalId),
            addEnabled: _canAddWorkout,
            duplicate: (item) => item.copy(clearIds: true),
            confirmDelete: _confirmAndRemoveWorkout,
            onAdd: () => _openAddWorkoutPicker(context),
            onChanged: (items) {
              if (items.length > maxWorkoutsPerPlanDay &&
                  items.length > _workingDay.workouts.length) {
                AppSnackBar.showError(
                  context,
                  'A day can have at most $maxWorkoutsPerPlanDay workouts.',
                );
                return;
              }
              _emitDayChange(_workingDay.copyWith(workouts: items));
            },
            itemBuilder: (_, _, item) => _buildWorkoutItem(item),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDayToggles(
    BuildContext context, {
    EdgeInsetsGeometry? contentPadding,
  }) {
    return [
      _buildDayToggle(
        context: context,
        icon: Icons.snooze,
        title: 'Rest day',
        value: _workingDay.isRestDay,
        contentPadding: contentPadding,
        onChanged: (value) => _handleRestDayChanged(context, value),
      ),
      if (!_workingDay.isRestDay) ...[
        const AppDivider(height: 1),
        _buildDayToggle(
          context: context,
          icon: Icons.event_available_outlined,
          title: 'Optional day',
          value: _workingDay.isOptional,
          contentPadding: contentPadding,
          onChanged: (value) => _emitDayChange(
            _workingDay.copyWith(
              isOptional: value,
              workouts: _workingDay.workouts
                  .map((w) => w.copy()..isOptional = value)
                  .toList(),
            ),
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final toggles = _buildDayToggles(
      context,
      contentPadding: widget.advanced
          ? null
          : EdgeInsets.symmetric(vertical: sizes.quarterPadding),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.advanced)
          AppFormSection(
            title: 'Day Settings',
            icon: Icons.tune,
            cardPadding: EdgeInsets.zero,
            child: Column(mainAxisSize: MainAxisSize.min, children: toggles),
          )
        else
          ...toggles,
        if (!_workingDay.isRestDay) ...[
          SizedBox(height: widget.advanced ? sizes.spacing : sizes.halfSpacing),
          _buildWorkoutsSection(context),
        ],
      ],
    );
  }

  Widget _buildDayToggle({
    required BuildContext context,
    required IconData icon,
    required String title,
    required bool value,
    required EdgeInsetsGeometry? contentPadding,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final fgColor = widget.isLoading
        ? colors.disabled
        : theme.colorScheme.onSurface;

    return AppSwitchTile(
      title: title,
      value: value,
      enabled: !widget.isLoading,
      leading: Icon(icon, color: fgColor, size: sizes.iconSm),
      contentPadding: contentPadding,
      titleStyle: TextStyle(
        fontSize: sizes.fontSize,
        fontWeight: FontWeight.w500,
        color: fgColor,
      ),
      onChanged: onChanged,
    );
  }
}
