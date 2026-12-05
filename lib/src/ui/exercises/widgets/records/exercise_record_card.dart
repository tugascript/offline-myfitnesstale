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
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/exercise_record_details.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/layout/delete_icon_button.dart';
import '../../../core/widgets/layout/edit_icon_button.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../cardio_metrics_label.dart';
import '../exercise_record_reps.dart';
import '../max_strength_label.dart';
import '../relative_date_label.dart';
import './editors/edit_exercise_record_modal.dart';

class ExerciseRecordCard extends StatelessWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final Units units;
  final ExerciseDto exercise;
  final ExerciseRecordDto record;
  final bool isLoading;

  const ExerciseRecordCard({
    super.key,
    required this.theme,
    required this.sizes,
    required this.units,
    required this.exercise,
    required this.record,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final cardioUnit = exercise.getDetails<CardioExerciseDetails>()?.unit;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.symmetric(vertical: sizes.margins / 2),
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: Column(
          children: [
            switch (record.details) {
              final StrengthExerciseRecordDetails strengthDetails =>
                LayoutBuilder(
                  builder: (context, constraints) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth.isFinite
                            ? constraints.maxWidth
                            : 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        spacing: sizes.halfSpacing,
                        children: [
                          ExerciseRecordReps(
                            units: units,
                            fontSize: sizes.fontSize,
                            reps: strengthDetails.reps,
                            weight: strengthDetails.weight,
                          ),
                          MaxStrengthLabel(
                            units: units,
                            maxStrength: strengthDetails.maxStrength,
                            fontSize: sizes.subtitleFontSize,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              final CardioExerciseRecordDetails cardioDetails => Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(bottom: sizes.halfSpacing),
                  child: CardioMetricsLabel(
                    mode: cardioDetails.mode,
                    quantity: cardioDetails.quantity,
                    durationSecs: cardioDetails.durationSecs,
                    unit: cardioUnit,
                    sizes: sizes,
                  ),
                ),
              ),
            },
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              mainAxisSize: MainAxisSize.max,
              children: [
                Flexible(
                  child: RelativeDateLabel(
                    units: units,
                    date: record.recordDate,
                    fontSize: sizes.fontSize,
                  ),
                ),
                SizedBox(width: sizes.halfSpacing),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EditIconButton(
                      sizes: sizes,
                      small: true,
                      isLoading: isLoading,
                      onEdit: () {
                        showDialog(
                          context: context,
                          builder: (context) => EditExerciseRecordModal(
                            theme: theme,
                            sizes: sizes,
                            isLoading: isLoading,
                            exercise: exercise,
                            units: units,
                            record: record,
                          ),
                        );
                      },
                    ),
                    DeleteIconButton(
                      sizes: sizes,
                      small: true,
                      isLoading: isLoading,
                      onDelete: () {
                        showDialog(
                          context: context,
                          builder: (context) => ConfirmationDialog(
                            title: "Delete Exercise Record",
                            content: "Are you sure you want to delete this exercise record?",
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
