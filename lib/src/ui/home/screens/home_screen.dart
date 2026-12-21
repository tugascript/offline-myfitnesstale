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

import '../../core/design_system/design_system.dart';
import '../../macros/view_models/macro_tracking_cubit.dart';
import '../../macros/view_models/states/macro_tracking_state.dart';
import '../../workout_plans/view_models/states/workout_plan_record_state.dart';
import '../../workout_plans/view_models/workout_plan_record_cubit.dart';
import '../view_models/profile_cubit.dart';
import '../view_models/states/profile_state.dart';
import '../widgets/active/active_plans_carousel.dart';
import '../widgets/quick_actions_widget.dart';
import '../widgets/welcome_section.dart';

class HomeScreen extends StatefulWidget {
  static const name = "home";

  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _hasAttemptedWorkoutLoad = false;
  bool _hasAttemptedMacroLoad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadActiveDataIfNeeded(context.read<ProfileCubit>().state);
    });
  }

  void _loadActiveDataIfNeeded(ProfileState profileState) {
    if (profileState.profile == null || profileState.isLoading) {
      return;
    }

    if (!_hasAttemptedWorkoutLoad) {
      final workoutPlanCubit = context.read<WorkoutPlanRecordCubit>();
      final workoutState = workoutPlanCubit.state;
      if (!workoutState.isLoading &&
          !workoutState.hasLoadedActivePlan &&
          workoutState.currentPlanRecord.workoutPlan == null) {
        _hasAttemptedWorkoutLoad = true;
        workoutPlanCubit.getLatestActivePlanRecord();
      } else if (workoutState.hasLoadedActivePlan ||
          workoutState.currentPlanRecord.workoutPlan != null) {
        _hasAttemptedWorkoutLoad = true;
      }
    }

    if (!_hasAttemptedMacroLoad) {
      final macroCubit = context.read<MacroTrackingCubit>();
      final macroState = macroCubit.state;
      if (!macroState.isLoadingActiveGoal &&
          !macroState.hasLoadedActiveGoal &&
          macroState.activeGoal == null) {
        _hasAttemptedMacroLoad = true;
        macroCubit.getActiveMacroGoal();
      } else if (macroState.hasLoadedActiveGoal ||
          macroState.activeGoal != null) {
        _hasAttemptedMacroLoad = true;
      }
    }
  }

  Widget _buildStartupErrorCard({
    required String message,
    required VoidCallback onRetry,
    Key? cardKey,
  }) {
    return AppCallout(
      key: cardKey,
      tone: AppCalloutTone.danger,
      icon: Icons.error_outline,
      message: message,
      action: AppElevatedButton(
        onPressed: onRetry,
        label: 'Retry',
        icon: Icons.refresh,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: "My Fitness Tale",
      showBackButton: false,
      scrollable: true,
      body: BlocListener<ProfileCubit, ProfileState>(
        listenWhen: (previous, current) =>
            previous.profile != current.profile ||
            previous.isLoading != current.isLoading,
        listener: (context, profileState) {
          _loadActiveDataIfNeeded(profileState);
        },
        child: BlocBuilder<ProfileCubit, ProfileState>(
          buildWhen: (previous, current) =>
              (previous.profile == null) != (current.profile == null) ||
              previous.isInitiated != current.isInitiated ||
              previous.isLoading != current.isLoading ||
              ((previous.profile == null || current.profile == null) &&
                  previous.error != current.error),
          builder: (context, profileState) {
            return BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
              buildWhen: (previous, current) =>
                  previous.hasLoadedActivePlan != current.hasLoadedActivePlan ||
                  previous.isLoading != current.isLoading ||
                  (previous.currentPlanRecord.workoutPlan == null) !=
                      (current.currentPlanRecord.workoutPlan == null) ||
                  previous.error != current.error,
              builder: (context, workoutPlanState) {
                return BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
                  buildWhen: (previous, current) =>
                      previous.hasLoadedActiveGoal !=
                          current.hasLoadedActiveGoal ||
                      previous.isLoadingActiveGoal !=
                          current.isLoadingActiveGoal ||
                      (previous.activeGoal == null) !=
                          (current.activeGoal == null) ||
                      previous.error != current.error,
                  builder: (context, macroState) {
                    final hasProfileError =
                        profileState.profile == null &&
                        profileState.error != null &&
                        !profileState.isLoading;

                    if (hasProfileError) {
                      return Padding(
                        padding: EdgeInsets.all(sizes.viewPadding),
                        child: _buildStartupErrorCard(
                          cardKey: const ValueKey('home-startup-error-card'),
                          message: profileState.error!.description,
                          onRetry: () =>
                              context.read<ProfileCubit>().loadInitialData(),
                        ),
                      );
                    }

                    final hasWorkoutError =
                        !workoutPlanState.hasLoadedActivePlan &&
                        workoutPlanState.error != null &&
                        workoutPlanState.currentPlanRecord.workoutPlan ==
                            null &&
                        !workoutPlanState.isLoading;
                    final hasMacroError =
                        !macroState.hasLoadedActiveGoal &&
                        macroState.error != null &&
                        macroState.activeGoal == null &&
                        !macroState.isLoadingActiveGoal;
                    final hasActiveLoadError = hasWorkoutError || hasMacroError;

                    final isProfileSkeleton =
                        !profileState.isInitiated ||
                        profileState.profile == null;
                    final isWorkoutSkeleton =
                        !workoutPlanState.hasLoadedActivePlan &&
                        workoutPlanState.isLoading &&
                        workoutPlanState.currentPlanRecord.workoutPlan == null;
                    final isNutritionSkeleton =
                        !macroState.hasLoadedActiveGoal &&
                        macroState.isLoadingActiveGoal &&
                        macroState.activeGoal == null;
                    final isLoading =
                        isProfileSkeleton ||
                        isWorkoutSkeleton ||
                        isNutritionSkeleton;

                    return AppSkeleton(
                      enabled: isLoading,
                      child: Container(
                        padding: EdgeInsets.all(sizes.viewPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Welcome Section
                            const WelcomeSection(),
                            SizedBox(height: sizes.betweenSpacing),

                            if (hasActiveLoadError) ...[
                              _buildStartupErrorCard(
                                cardKey: const ValueKey(
                                  'home-active-load-error-card',
                                ),
                                message:
                                    workoutPlanState.error?.description ??
                                    macroState.error!.description,
                                onRetry: () {
                                  if (hasWorkoutError) {
                                    context
                                        .read<WorkoutPlanRecordCubit>()
                                        .getLatestActivePlanRecord();
                                  }
                                  if (hasMacroError) {
                                    context
                                        .read<MacroTrackingCubit>()
                                        .getActiveMacroGoal();
                                  }
                                },
                              ),
                              SizedBox(height: sizes.betweenSpacing),
                            ],

                            // Active workout plan and macro goal
                            const ActivePlansCarousel(),
                            SizedBox(height: sizes.betweenSpacing),

                            // Quick Actions
                            const QuickActionsWidget(),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
