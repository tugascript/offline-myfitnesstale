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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import 'create_cardio_exercise_record_modal.dart';
import 'edit_cardio_exercise_record_modal.dart';

class LatestCardioExerciseRecord extends StatefulWidget {
  final ExerciseDto exercise;
  final Units units;

  const LatestCardioExerciseRecord({
    super.key,
    required this.exercise,
    this.units = Units.metric,
  });

  @override
  State<LatestCardioExerciseRecord> createState() =>
      _LatestCardioExerciseRecordState();
}

class _LatestCardioExerciseRecordState
    extends State<LatestCardioExerciseRecord> {
  @override
  void initState() {
    super.initState();
    context.read<ExerciseRecordCubit>().getLatestCardioExerciseRecord(
      exerciseId: widget.exercise.id,
    );
  }

  @override
  void didUpdateWidget(covariant LatestCardioExerciseRecord oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      context.read<ExerciseRecordCubit>().getLatestCardioExerciseRecord(
        exerciseId: widget.exercise.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.exercise.details as CardioExerciseDetails;
    final sizes = context.appSizes;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final isLoading = state.isLoadingLatestCardio;
        final record =
            state.latestCardioRecord?.exerciseId == widget.exercise.id
            ? state.latestCardioRecord
            : null;

        if (!isLoading && state.latestCardioError != null && record == null) {
          return ExerciseProgressErrorCard(
            message: state.latestCardioError!.description,
            onRetry: () {
              context.read<ExerciseRecordCubit>().getLatestCardioExerciseRecord(
                exerciseId: widget.exercise.id,
              );
            },
          );
        }

        if (!isLoading && record == null) {
          return AppEmptyState(
            icon: Icons.directions_run,
            title: 'No Cardio Records Yet',
            subtitle:
                'Log your first ${widget.exercise.name} session to start tracking progress.',
            actions: [
              AppElevatedButton(
                onPressed: () {
                  showAppModal(
                    context: context,
                    builder: (_) => CreateCardioExerciseRecordModal(
                      exercise: widget.exercise,
                      units: widget.units,
                    ),
                  );
                },
                label: 'Log Record',
                icon: Icons.add,
              ),
            ],
          );
        }

        if (isLoading && record == null) {
          return AppSkeleton.listPlaceholder(itemCount: 1);
        }

        final resolvedUnit = details.unit.trim().isNotEmpty
            ? details.unit.trim()
            : 'units';
        final rate = record!.ratePerMinute;
        final colors = context.appColors;

        return AppSkeleton(
          enabled: isLoading,
          child: LatestRecordCard(
            title: 'Latest Record',
            onEdit: state.isMutating
                ? null
                : () {
                    showAppModal(
                      context: context,
                      builder: (_) => EditCardioExerciseRecordModal(
                        exercise: widget.exercise,
                        record: record,
                        units: widget.units,
                      ),
                    );
                  },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      Formatters.formatDate(widget.units, record.recordDate),
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                    AppBadge(
                      label: EnumDisplayNames.getCardioBaseModeDisplayName(
                        record.mode,
                      ),
                      color: colors.secondary,
                      isCompact: true,
                    ),
                  ],
                ),
                SizedBox(height: sizes.halfSpacing),
                Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.halfSpacing,
                  children: [
                    if (record.quantity > 0)
                      Text(
                        '${record.quantity} $resolvedUnit',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (record.durationSecs > 0)
                      Text(
                        Formatters.formatDuration(record.durationSecs),
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (rate != null)
                      Text(
                        '${rate.toStringAsFixed(1)} $resolvedUnit/min',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.textMuted,
                        ),
                      ),
                    if (record.rpe != null)
                      Text(
                        'RPE ${record.rpe}/10',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
