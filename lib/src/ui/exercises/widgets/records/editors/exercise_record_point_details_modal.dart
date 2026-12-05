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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../../data/utils/exercise_record_details.dart';
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/layout/app_modal.dart';
import '../../../../core/widgets/mutation_buttons.dart';
import '../../../view_models/exercise_record_cubit.dart';
import '../../cardio_metrics_label.dart';
import '../../exercise_record_reps.dart';
import '../../max_strength_label.dart';
import '../../relative_date_label.dart';
import './edit_exercise_record_modal.dart';

class ExerciseRecordPointDetailsModal extends StatelessWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final Units units;
  final ExerciseDto exercise;
  final ExerciseRecordDto record;
  final bool isLoading;

  const ExerciseRecordPointDetailsModal({
    super.key,
    required this.theme,
    required this.sizes,
    required this.units,
    required this.exercise,
    required this.record,
    required this.isLoading,
  });

  static Future<void> show({
    required BuildContext context,
    required ThemeData theme,
    required DataDisplaySizesList sizes,
    required Units units,
    required ExerciseRecordDto record,
    required ExerciseDto exercise,
    required bool isLoading,
  }) {
    return showDialog(
      context: context,
      builder: (context) => ExerciseRecordPointDetailsModal(
        theme: theme,
        sizes: sizes,
        isLoading: isLoading,
        units: units,
        record: record,
        exercise: exercise,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardioUnit = exercise.getDetails<CardioExerciseDetails>()?.unit;

    return AppModal(
      theme: theme,
      sizes: sizes,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${exercise.name} Record",
            style: TextStyle(
              fontSize: sizes.titleFontSize,
              fontWeight: FontWeight.bold,
            ),
            softWrap: true,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: sizes.spacing),
          switch (record.details) {
            final StrengthExerciseRecordDetails strengthDetails => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MaxStrengthLabel(
                  units: units,
                  maxStrength: strengthDetails.maxStrength,
                  fontSize: sizes.subtitleFontSize,
                ),
                SizedBox(height: sizes.spacing),
                ExerciseRecordReps(
                  units: units,
                  fontSize: sizes.fontSize,
                  reps: strengthDetails.reps,
                  weight: strengthDetails.weight,
                ),
              ],
            ),
            final CardioExerciseRecordDetails cardioDetails =>
              CardioMetricsLabel(
                mode: cardioDetails.mode,
                quantity: cardioDetails.quantity,
                durationSecs: cardioDetails.durationSecs,
                unit: cardioUnit,
                sizes: sizes,
              ),
          },
          SizedBox(height: sizes.spacing),
          RelativeDateLabel(
            units: units,
            date: record.recordDate,
            fontSize: sizes.fontSize,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          SizedBox(height: sizes.spacing),
          MutationButtons(
            padding: 0,
            theme: theme,
            sizes: sizes,
            isLoading: isLoading,
            onEdit: () {
              Navigator.of(context).pop();
              showDialog(
                context: context,
                builder: (context) => EditExerciseRecordModal(
                  theme: theme,
                  sizes: sizes,
                  isLoading: isLoading,
                  units: units,
                  exercise: exercise,
                  record: record,
                ),
              );
            },
            onDelete: () {
              Navigator.of(context).pop();
              showDialog(
                context: context,
                builder: (context) => ConfirmationDialog(
                  title: "Delete Exercise Record",
                  content:
                      "Are you sure you want to delete this exercise record?",
                  confirmLabel: "Delete",
                  isDestructive: true,
                  onConfirm: () async {
                    await context
                        .read<ExerciseRecordCubit>()
                        .deleteExerciseRecord(record.id);
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
