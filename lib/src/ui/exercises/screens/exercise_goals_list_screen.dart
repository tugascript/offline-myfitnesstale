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

import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/exercise_record_cubit.dart';
import '../view_models/states/exercise_record_state.dart';
import '../widgets/cardio_goal/active_cardio_goal_card.dart';
import '../widgets/cardio_goal/cardio_goal_history.dart';
import '../widgets/cardio_goal/create_cardio_goal_modal.dart';
import '../widgets/strength_goal/active_strength_goal_card.dart';
import '../widgets/strength_goal/create_strength_goal_modal.dart';
import '../widgets/strength_goal/strength_goal_history.dart';

class ExerciseGoalsListScreen extends StatefulWidget {
  static const name = 'exercise-goals';

  final ExerciseType initialType;

  const ExerciseGoalsListScreen({
    super.key,
    this.initialType = ExerciseType.strength,
  });

  @override
  State<ExerciseGoalsListScreen> createState() =>
      _ExerciseGoalsListScreenState();
}

class _ExerciseGoalsListScreenState extends State<ExerciseGoalsListScreen> {
  final ScrollController _scrollController = ScrollController();
  late ExerciseType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _loadGoalsForType(_selectedType);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ExerciseGoalsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialType != widget.initialType) {
      _switchType(widget.initialType, triggerRebuild: false);
    }
  }

  void _loadGoalsForType(ExerciseType type) {
    final cubit = context.read<ExerciseRecordCubit>();
    switch (type) {
      case ExerciseType.strength:
        cubit.getActiveStrengthGoal();
        cubit.getStrengthGoals();
      case ExerciseType.cardio:
        cubit.getActiveCardioGoal();
        cubit.getCardioGoals();
    }
  }

  void _switchType(ExerciseType nextType, {required bool triggerRebuild}) {
    if (nextType == _selectedType) return;
    final previousType = _selectedType;
    if (triggerRebuild) {
      setState(() {
        _selectedType = nextType;
      });
    } else {
      _selectedType = nextType;
    }
    context.read<ExerciseRecordCubit>().cancelGoalRequests(previousType);
    _loadGoalsForType(nextType);
  }

  void _onTypeChanged(ExerciseType nextType) {
    if (nextType == _selectedType) return;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _switchType(nextType, triggerRebuild: true);
  }

  bool _isErrorForSelectedType(ExerciseRecordState state) {
    final error = state.error;
    if (error == null) return false;
    if (state.errorGoalType != null) {
      return state.errorGoalType == _selectedType;
    }
    final isStrengthLoadError =
        error == state.activeGoalError || error == state.goalsError;
    final isCardioLoadError =
        error == state.activeCardioGoalError || error == state.cardioGoalsError;
    if (_selectedType == ExerciseType.strength &&
        isCardioLoadError &&
        !isStrengthLoadError) {
      return false;
    }
    if (_selectedType == ExerciseType.cardio &&
        isStrengthLoadError &&
        !isCardioLoadError) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Strength & Cardio Goals',
      scrollable: false,
      body: BlocBuilder<ProfileCubit, ProfileState>(
        buildWhen: (previous, current) =>
            previous.system?.units != current.system?.units,
        builder: (context, profileState) {
          final units = profileState.system?.units ?? Units.metric;

          return BlocListener<ExerciseRecordCubit, ExerciseRecordState>(
            listenWhen: (previous, current) =>
                (ModalRoute.of(context)?.isCurrent ?? true) &&
                current.error != null &&
                current.error != previous.error &&
                _isErrorForSelectedType(current),
            listener: (context, state) {
              if (state.error != null) {
                AppSnackBar.showError(context, state.error!.description);
              }
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    sizes.viewPadding,
                    sizes.viewPadding,
                    sizes.viewPadding,
                    sizes.spacing,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ExerciseTypeToggle(
                          key: const ValueKey('exercise-goals-type-toggle'),
                          selectedType: _selectedType,
                          onChanged: _onTypeChanged,
                        ),
                        SizedBox(height: sizes.spacing),
                        if (_selectedType == ExerciseType.strength)
                          ActiveStrengthGoalCard(units: units)
                        else
                          ActiveCardioGoalCard(units: units),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: sizes.viewPadding),
                  sliver: _selectedType == ExerciseType.strength
                      ? StrengthGoalHistory(
                          units: units,
                          scrollController: _scrollController,
                          bottomClearance: sizes.buttonSize * 1.5,
                        )
                      : CardioGoalHistory(
                          units: units,
                          scrollController: _scrollController,
                          bottomClearance: sizes.buttonSize * 1.5,
                        ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: AppFab(
        key: ValueKey(
          _selectedType == ExerciseType.strength
              ? 'strength-goal-add-fab'
              : 'cardio-goal-add-fab',
        ),
        tooltip: _selectedType == ExerciseType.strength
            ? 'Create strength goal'
            : 'Create cardio goal',
        onPressed: () {
          showAppModal(
            context: context,
            builder: (_) => _selectedType == ExerciseType.strength
                ? const CreateStrengthGoalModal()
                : const CreateCardioGoalModal(),
          );
        },
      ),
    );
  }
}
