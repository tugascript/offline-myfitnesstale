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
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/exercise_cubit.dart';
import '../view_models/exercise_record_cubit.dart';
import '../view_models/states/exercise_record_state.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/cardio_records/cardio_exercise_records_history.dart';
import '../widgets/cardio_records/create_cardio_exercise_record_modal.dart';
import '../widgets/cardio_records/latest_cardio_exercise_record.dart';
import '../widgets/records/editors/create_exercise_record_modal.dart';
import '../widgets/records/exercise_records_history.dart';
import '../widgets/records/latest_exercise_record.dart';

class ExerciseRecordsListScreen extends StatefulWidget {
  static const name = "exercises-records";

  final int exerciseId;

  const ExerciseRecordsListScreen({super.key, required this.exerciseId});

  @override
  State<ExerciseRecordsListScreen> createState() =>
      _ExerciseRecordsListScreenState();
}

class _ExerciseRecordsListScreenState extends State<ExerciseRecordsListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.selectedExercise?.id != widget.exerciseId) {
      cubit.getExercise(widget.exerciseId);
    }
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exerciseId != widget.exerciseId) {
      final cubit = context.read<ExerciseCubit>();
      if (cubit.state.selectedExercise?.id != widget.exerciseId) {
        cubit.getExercise(widget.exerciseId);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<ExerciseCubit, ExerciseState>(
      builder: (context, exerciseState) {
        final selectedExercise =
            exerciseState.selectedExercise?.id == widget.exerciseId
            ? exerciseState.selectedExercise
            : null;
        if (exerciseState.isLoading && selectedExercise == null) {
          return AppScaffold(
            title: "Exercise Records",
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        if (selectedExercise == null) {
          return AppEntityErrorScreen(
            entityName: 'Exercise',
            errorDescription: exerciseState.error?.description,
          );
        }

        return BlocBuilder<ProfileCubit, ProfileState>(
          buildWhen: (previous, current) =>
              previous.system?.units != current.system?.units,
          builder: (context, profileState) {
            final units = profileState.system?.units ?? Units.metric;
            return AppScaffold(
              title: "${selectedExercise.name} Records",
              isEntity: true,
              scrollable: false,
              body: BlocListener<ExerciseRecordCubit, ExerciseRecordState>(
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
                    if (selectedExercise.type == ExerciseType.cardio) ...[
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          sizes.viewPadding,
                          sizes.viewPadding,
                          sizes.viewPadding,
                          sizes.doubleSpacing,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: LatestCardioExerciseRecord(
                            exercise: selectedExercise,
                            units: units,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: sizes.viewPadding,
                        ),
                        sliver: CardioExerciseRecordsHistory(
                          exercise: selectedExercise,
                          units: units,
                          scrollController: _scrollController,
                          fillRemaining: true,
                          bottomClearance: sizes.buttonSize * 1.5,
                        ),
                      ),
                    ] else ...[
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          sizes.viewPadding,
                          sizes.viewPadding,
                          sizes.viewPadding,
                          sizes.doubleSpacing,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: LatestExerciseRecord(
                            units: units,
                            exercise: selectedExercise,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: sizes.viewPadding,
                        ),
                        sliver: ExerciseRecordsHistory(
                          units: units,
                          exercise: selectedExercise,
                          scrollController: _scrollController,
                          fillRemaining: true,
                          bottomClearance: sizes.buttonSize * 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              floatingActionButton: AppFab(
                key: const ValueKey('exercise-record-add'),
                tooltip: selectedExercise.type == ExerciseType.cardio
                    ? 'Create cardio record'
                    : 'Create exercise record',
                onPressed: () {
                  showAppModal(
                    context: context,
                    builder: (_) => selectedExercise.type == ExerciseType.cardio
                        ? CreateCardioExerciseRecordModal(
                            exercise: selectedExercise,
                            units: units,
                          )
                        : CreateExerciseRecordModal(
                            units: units,
                            exerciseId: widget.exerciseId,
                          ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
