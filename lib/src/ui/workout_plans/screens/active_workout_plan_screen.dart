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

class ActiveWorkoutPlanScreen extends StatefulWidget {
  final int workoutPlanId;
  final bool preserveBonusExecution;

  const ActiveWorkoutPlanScreen({
    super.key,
    required this.workoutPlanId,
    this.preserveBonusExecution = false,
  });

  @override
  State<ActiveWorkoutPlanScreen> createState() =>
      _ActiveWorkoutPlanScreenState();
}

class _ActiveWorkoutPlanScreenState extends State<ActiveWorkoutPlanScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final cubit = context.read<WorkoutPlanRecordCubit>();
        final current = cubit.state.currentPlanRecord;
        final canReuseLoaded = widget.preserveBonusExecution
            ? current.canDisplayExecutionForPlan(widget.workoutPlanId)
            : current.isActiveInProgressPlan(widget.workoutPlanId);
        if (!cubit.state.isLoading && !canReuseLoaded) {
          cubit.getOrCreateActivePlanRecord(widget.workoutPlanId);
        }
      }
    });
  }

  void _confirmDeleteRecord(int recordId) {
    final cubit = context.read<WorkoutPlanRecordCubit>();
    confirmDeletePlanRecord(
      context,
      onConfirm: () async {
        if (!mounted || _isDeleting) return;
        setState(() => _isDeleting = true);
        final deleted = await cubit.deleteWorkoutPlanRecord(recordId);
        if (!mounted) return;
        if (!deleted) {
          setState(() => _isDeleting = false);
          return;
        }
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(
            Routes.workoutPlanDetail.name.replaceFirst(
              ':id',
              widget.workoutPlanId.toString(),
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.currentPlanRecord != current.currentPlanRecord ||
          previous.error != current.error,
      listenWhen: (previous, current) =>
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          current.error != null &&
          current.error != previous.error &&
          current.currentPlanRecord.workoutPlan != null,
      listener: (context, state) {
        AppSnackBar.showError(context, state.error!.description);
      },
      builder: (context, state) {
        final isBusy = state.isLoading || _isDeleting;
        final current = state.currentPlanRecord;
        final activeRecord = current.currentPlanRecord;

        if (current.workoutPlan == null && !isBusy) {
          return AppEntityErrorScreen(
            entityName: 'Workout Plan',
            errorDescription: state.error?.description,
          );
        }

        final canDelete =
            !isBusy &&
            current.workoutPlan?.id == widget.workoutPlanId &&
            activeRecord != null;

        return AppScaffold(
          title: current.workoutPlan?.name ?? 'Active Workout Plan',
          homeEnabled: !isBusy,
          isEntity: false,
          actions: [
            ActivePlanAppBarMenu(
              state: current,
              isLoading: isBusy,
              deleteItemKey: const ValueKey(
                'active-workout-plan-record-delete',
              ),
              onDelete: canDelete
                  ? () => _confirmDeleteRecord(activeRecord.id)
                  : null,
            ),
          ],
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: ActiveWorkoutPlanContent(state: current, isLoading: isBusy),
          ),
        );
      },
    );
  }
}
