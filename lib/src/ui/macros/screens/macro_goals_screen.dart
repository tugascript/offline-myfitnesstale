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

import '../../../data/repositories/core/editor_draft_repository.dart';
import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../core/view_models/states/common_state.dart';
import '../view_models/macro_tracking_cubit.dart';
import '../view_models/states/macro_tracking_state.dart';
import '../widgets/goals/active_macro_goal.dart';
import '../widgets/goals/macro_goal_history.dart';
import 'macro_goal_edit_screen.dart';

class MacroGoalsScreen extends StatefulWidget {
  static const name = 'macro_goals';

  const MacroGoalsScreen({super.key});

  @override
  State<MacroGoalsScreen> createState() => _MacroGoalsScreenState();
}

class _MacroGoalsScreenState extends State<MacroGoalsScreen> {
  final ScrollController _scrollController = ScrollController();
  int _draftListKey = 0;
  ErrorState? _lastShownError;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<MacroTrackingCubit>();
    cubit.getActiveMacroGoal();
    cubit.getMacroGoals();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isBottom) {
      final cubit = context.read<MacroTrackingCubit>();
      final state = cubit.state;
      if (!state.isLoadingGoalHistory &&
          state.goalHistoryError == null &&
          state.goalPagination.total > state.goalHistory.length) {
        cubit.getMacroGoals(
          offset: state.goalHistory.length,
          limit: state.goalPagination.limit,
        );
      }
    }
  }

  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    return currentScroll >= (maxScroll * 0.9);
  }

  Future<void> _openGoalEditor({
    MacroGoalDto? existingGoal,
    String? draftScope,
  }) async {
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final String location;
      if (existingGoal != null) {
        location = Routes.macroGoalEdit.name.replaceFirst(
          ':id',
          existingGoal.id.toString(),
        );
      } else if (draftScope != null) {
        location = Uri(
          path: Routes.macroGoalCreate.name,
          queryParameters: {'draftScope': draftScope},
        ).toString();
      } else {
        location = Routes.macroGoalCreate.name;
      }
      await router.push(location);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => existingGoal != null
              ? MacroGoalEditScreen.edit(goalId: existingGoal.id)
              : MacroGoalEditScreen.create(draftScope: draftScope),
        ),
      );
    }
    if (mounted) {
      setState(() => _draftListKey++);
    }
  }

  Future<void> _openDraft(UnpublishedDraftEntry entry) async {
    await _openGoalEditor(draftScope: entry.scope);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Macro Goals',
      body: BlocListener<MacroTrackingCubit, MacroTrackingState>(
        listenWhen: (previous, current) =>
            ModalRoute.of(context)?.isCurrent ?? true,
        listener: (context, state) {
          if (state.error == null || state.isLoading) {
            _lastShownError = null;
          } else if (state.error != _lastShownError) {
            _lastShownError = state.error;
            AppSnackBar.showError(context, state.error!.description);
          }
        },
        child: BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
          builder: (context, state) {
            return CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    sizes.viewPadding,
                    sizes.viewPadding,
                    sizes.viewPadding,
                    sizes.doubleSpacing,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: UnpublishedEditors(
                          key: ValueKey(_draftListKey),
                          kinds: const ['macro_goal'],
                          onSelect: _openDraft,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: ActiveMacroGoal(
                          activeGoal: state.activeGoal,
                          isLoading: state.isLoadingActiveGoal,
                          hasLoaded: state.hasLoadedActiveGoal,
                          hasError: state.activeGoalError != null,
                          onCreateGoal: _openGoalEditor,
                          onEditGoal: (goal) =>
                              _openGoalEditor(existingGoal: goal),
                          onRetry: () => context
                              .read<MacroTrackingCubit>()
                              .getActiveMacroGoal(),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: sizes.viewPadding),
                  sliver: MacroGoalHistory(
                    goals: state.goalHistory,
                    activeGoalId: state.activeGoal?.id,
                    isLoading: state.isLoadingGoalHistory,
                    hasLoaded: state.hasLoadedGoalHistory,
                    hasError: state.goalHistoryError != null,
                    errorDescription: state.goalHistoryError?.description,
                    fillRemaining: true,
                    bottomClearance: sizes.buttonSize * 1.5,
                    onRetry: () =>
                        context.read<MacroTrackingCubit>().getMacroGoals(),
                    onLoadMoreRetry: () =>
                        context.read<MacroTrackingCubit>().getMacroGoals(
                          offset: state.goalHistory.length,
                          limit: state.goalPagination.limit,
                        ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('macro-goal-add-fab'),
        tooltip: 'Add Macro Goal',
        onPressed: _openGoalEditor,
      ),
    );
  }
}
