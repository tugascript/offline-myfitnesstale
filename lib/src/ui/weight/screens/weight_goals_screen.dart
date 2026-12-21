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
import '../view_models/states/weight_record_state.dart';
import '../view_models/weight_record_cubit.dart';
import '../widgets/goal/active/active_weight_goal.dart';
import '../widgets/goal/editor/create_weight_goal_modal.dart';
import '../widgets/goal/history/weight_goal_history.dart';

class WeightGoalScreen extends StatefulWidget {
  static const name = 'weight-goal';

  const WeightGoalScreen({super.key});

  @override
  State<WeightGoalScreen> createState() => _WeightGoalScreenState();
}

class _WeightGoalScreenState extends State<WeightGoalScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    if (currentScroll < maxScroll * 0.9) return;

    final cubit = context.read<WeightRecordCubit>();
    final state = cubit.state;
    if (!state.isLoadingGoals &&
        state.goalsError == null &&
        state.goalPagination.total > state.weightGoals.length) {
      cubit.getWeightGoals(
        skipInProgress: true,
        offset: state.weightGoals.length,
        limit: state.goalPagination.limit,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Weight Goals',
      body: BlocListener<WeightRecordCubit, WeightRecordState>(
        listenWhen: (previous, current) =>
            (ModalRoute.of(context)?.isCurrent ?? true) &&
            current.error != null &&
            current.error != previous.error,
        listener: (context, state) {
          if (state.error != null) {
            AppSnackBar.showError(context, state.error!.description);
          }
        },
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.all(sizes.viewPadding),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: sizes.betweenSpacing),
                      child: const ActiveWeightGoal(),
                    ),
                  ),
                  const WeightGoalHistory(),
                  SliverToBoxAdapter(
                    child: SizedBox(height: sizes.buttonSize * 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('weight-goal-add'),
        tooltip: 'Create weight goal',
        onPressed: () {
          showAppModal(
            context: context,
            builder: (_) => const CreateWeightGoalModal(),
          );
        },
      ),
    );
  }
}
