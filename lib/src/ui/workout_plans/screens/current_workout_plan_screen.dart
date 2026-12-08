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

import '../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/sizes/screen_size.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/layout/app_scaffold.dart';
import '../view_models/states/workout_plan_record_state.dart';
import '../view_models/workout_plan_record_cubit.dart';
import '../widgets/active/active_workout_plan_content.dart';
import '../widgets/active/current_workout_plan_placeholder.dart';

class CurrentWorkoutPlanScreen extends StatefulWidget {
  final bool isVisible;

  const CurrentWorkoutPlanScreen({super.key, this.isVisible = true});

  @override
  State<CurrentWorkoutPlanScreen> createState() =>
      _CurrentWorkoutPlanScreenState();
}

class _CurrentWorkoutPlanScreenState extends State<CurrentWorkoutPlanScreen> {
  bool _refreshing = false;
  bool _hasLoaded = false;

  bool _canReuseLoadedState(WorkoutPlanRecordState state) =>
      state.hasLoadedActivePlan && !state.isLoading && state.error == null;

  bool _canDisplayCurrentExecution(CurrentWorkoutPlanRecordState current) {
    final plan = current.workoutPlan;
    final record = current.currentPlanRecord;
    if (plan == null || record == null) return false;
    if (record.status == ProgressStatus.inProgress) return true;
    return (record.status == ProgressStatus.completed ||
            record.status == ProgressStatus.skipped) &&
        WorkoutPlanScheduleUtils.hasUnfinishedOptionalWorkouts(
          weeks: plan.weeks,
          workoutPlanRecord: record,
        );
  }

  @override
  void initState() {
    super.initState();
    final cubit = context.read<WorkoutPlanRecordCubit>();
    if (_canReuseLoadedState(cubit.state)) {
      _hasLoaded = true;
    } else if (widget.isVisible) {
      _scheduleRefresh();
    }
  }

  @override
  void didUpdateWidget(CurrentWorkoutPlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible && !_refreshing) {
      final cubit = context.read<WorkoutPlanRecordCubit>();
      if (_canReuseLoadedState(cubit.state)) {
        _hasLoaded = true;
      } else {
        _scheduleRefresh();
      }
    }
  }

  void _scheduleRefresh() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh({bool force = false}) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final cubit = context.read<WorkoutPlanRecordCubit>();
    try {
      // The dashboard and plan actions share this Cubit. Let their load finish
      // before refreshing the current execution.
      if (cubit.state.isLoading) {
        await cubit.stream.firstWhere((state) => !state.isLoading);
      }
      if (!mounted) return;
      if (force || !_canReuseLoadedState(cubit.state)) {
        await cubit.getLatestActivePlanRecord();
      }
    } finally {
      if (mounted) {
        setState(() {
          _refreshing = false;
          _hasLoaded = true;
        });
      }
    }
  }

  Future<void> _openAllPlans() async {
    await context.push(Routes.workoutPlanList.name);
    if (mounted) await _refresh(force: true);
  }

  void _confirmDeleteRecord(int recordId) {
    final cubit = context.read<WorkoutPlanRecordCubit>();
    showDialog(
      context: context,
      builder: (_) => ConfirmationDialog(
        title: 'Delete Workout Plan Record',
        icon: Icons.delete,
        content: 'Are you sure you want to delete this workout plan record? This action cannot be undone.',
        confirmLabel: 'Delete',
        isDestructive: true,
        onConfirm: () {
          cubit.deleteWorkoutPlanRecord(recordId);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sizes = DataDisplaySizes.getDataDisplaySizes(
      BreakPoint.fromContext(context).screenSize,
    );
    return AppScaffold(
      title: 'Current Plan',
      showBackButton: false,
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
          listenWhen: (previous, current) =>
              widget.isVisible &&
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              current.error != null &&
              current.error != previous.error &&
              current.hasLoadedActivePlan &&
              _canDisplayCurrentExecution(current.currentPlanRecord),
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.error!.description),
                backgroundColor: theme.colorScheme.error,
              ),
            );
          },
          builder: (context, state) {
            if (!_hasLoaded || _refreshing || state.isLoading) {
              return ActiveWorkoutPlanContent(
                state: state.currentPlanRecord,
                isLoading: true,
                sizes: sizes,
              );
            }
            if (state.error != null && !state.hasLoadedActivePlan) {
              return CurrentWorkoutPlanPlaceholder(
                sizes: sizes,
                errorDescription: state.error!.description,
                onRetry: () => _refresh(force: true),
              );
            }
            final current = state.currentPlanRecord;
            final activeRecord = current.currentPlanRecord;
            if (activeRecord == null || !_canDisplayCurrentExecution(current)) {
              return CurrentWorkoutPlanPlaceholder(
                sizes: sizes,
                onRetry: () => _refresh(force: true),
                onBrowsePlans: _openAllPlans,
              );
            }
            return ActiveWorkoutPlanContent(
              state: current,
              isLoading: false,
              sizes: sizes,
              onDelete: () => _confirmDeleteRecord(activeRecord.id),
            );
          },
        ),
      ),
    );
  }
}
