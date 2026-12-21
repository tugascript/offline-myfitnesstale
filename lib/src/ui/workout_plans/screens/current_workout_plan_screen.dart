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

import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/states/workout_plan_record_state.dart';
import '../view_models/workout_plan_record_cubit.dart';
import '../widgets/active/active_plan_actions.dart';
import '../widgets/active/active_plan_app_bar_menu.dart';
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
    confirmDeletePlanRecord(
      context,
      onConfirm: () => cubit.deleteWorkoutPlanRecord(recordId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.hasLoadedActivePlan != current.hasLoadedActivePlan ||
          previous.currentPlanRecord != current.currentPlanRecord ||
          previous.error != current.error,
      listenWhen: (previous, current) =>
          widget.isVisible &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          current.error != null &&
          current.error != previous.error &&
          current.hasLoadedActivePlan &&
          current.currentPlanRecord.canDisplayCurrentExecution,
      listener: (context, state) {
        AppSnackBar.showError(context, state.error!.description);
      },
      builder: (context, state) {
        final showPlaceholder =
            state.error != null && !state.hasLoadedActivePlan;
        final current = state.currentPlanRecord;
        final activeRecord = current.currentPlanRecord;
        final canDisplay = current.canDisplayCurrentExecution;
        final isLoaded =
            _hasLoaded &&
            !_refreshing &&
            !state.isLoading &&
            !showPlaceholder &&
            activeRecord != null &&
            canDisplay;

        Widget body;
        if (!_hasLoaded || _refreshing || state.isLoading) {
          body = ActiveWorkoutPlanContent(state: current, isLoading: true);
        } else if (showPlaceholder) {
          body = CurrentWorkoutPlanPlaceholder(
            errorDescription: state.error!.description,
            onRetry: () => _refresh(force: true),
          );
        } else if (activeRecord == null || !canDisplay) {
          body = CurrentWorkoutPlanPlaceholder(
            onRetry: () => _refresh(force: true),
            onBrowsePlans: _openAllPlans,
          );
        } else {
          body = ActiveWorkoutPlanContent(state: current, isLoading: false);
        }

        return AppScaffold(
          title: isLoaded
              ? (current.workoutPlan?.name ?? 'Current Plan')
              : 'Current Plan',
          showBackButton: false,
          actions: [
            if (isLoaded)
              ActivePlanAppBarMenu(
                state: current,
                isLoading: false,
                deleteItemKey: const ValueKey(
                  'current-workout-plan-record-delete',
                ),
                onDelete: () => _confirmDeleteRecord(activeRecord.id),
              ),
          ],
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: body,
          ),
        );
      },
    );
  }
}
