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
import '../../core/sizes/data_display_sizes.dart';
import '../../core/sizes/screen_size.dart';
import '../../core/widgets/layout/responsive_scaffold.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/exercise_record_cubit.dart';
import '../view_models/states/exercise_record_state.dart';
import '../widgets/cardio_goal/active_cardio_goal_card.dart';
import '../widgets/cardio_goal/cardio_goal_history.dart';
import '../widgets/cardio_goal/create_cardio_goal_modal.dart';
import '../widgets/exercise_type_toggle.dart';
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
  late ExerciseType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _loadGoalsForType(_selectedType);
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

  void _onTypeChanged(ExerciseType nextType) =>
      _switchType(nextType, triggerRebuild: true);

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
    final theme = Theme.of(context);
    final breakpoints = BreakPoint.fromContext(context);
    final sizes = DataDisplaySizes.getDataDisplaySizes(breakpoints.screenSize);

    return ResponsiveScaffold(
      title: 'Strength & Cardio Goals',
      body: BlocBuilder<ProfileCubit, ProfileState>(
        builder: (context, profileState) {
          final units = profileState.system?.units ?? Units.metric;

          return Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: BlocConsumer<ExerciseRecordCubit, ExerciseRecordState>(
              listenWhen: (previous, current) =>
                  current.error != null &&
                  current.error != previous.error &&
                  _isErrorForSelectedType(current),
              listener: (context, state) {
                if (state.error != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(state.error!.description),
                      backgroundColor: theme.colorScheme.error,
                    ),
                  );
                }
              },
              builder: (context, state) {
                return Column(
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExerciseTypeToggle(
                      key: const ValueKey('exercise-goals-type-toggle'),
                      selectedType: _selectedType,
                      onChanged: _onTypeChanged,
                      sizes: sizes,
                    ),
                    SizedBox(height: sizes.spacing),
                    if (_selectedType == ExerciseType.strength) ...[
                      ActiveStrengthGoalCard(
                        sizes: sizes,
                        theme: theme,
                        units: units,
                      ),
                      SizedBox(height: sizes.spacing),
                      StrengthGoalHistory(
                        theme: theme,
                        breakPoint: breakpoints,
                        sizes: sizes,
                        units: units,
                      ),
                    ] else ...[
                      ActiveCardioGoalCard(
                        sizes: sizes,
                        theme: theme,
                        units: units,
                      ),
                      SizedBox(height: sizes.spacing),
                      CardioGoalHistory(
                        theme: theme,
                        breakPoint: breakpoints,
                        sizes: sizes,
                        units: units,
                      ),
                    ],
                  ],
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: ValueKey(
          _selectedType == ExerciseType.strength
              ? 'strength-goal-add-fab'
              : 'cardio-goal-add-fab',
        ),
        elevation: sizes.elevation,
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => _selectedType == ExerciseType.strength
                ? CreateStrengthGoalModal(theme: theme, sizes: sizes)
                : CreateCardioGoalModal(theme: theme, sizes: sizes),
          );
        },
        child: Icon(Icons.add, size: sizes.buttonIconSize),
      ),
    );
  }
}
