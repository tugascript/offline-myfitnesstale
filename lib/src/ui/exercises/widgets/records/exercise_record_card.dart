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
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../exercise_record_reps.dart';
import '../max_strength_label.dart';
import '../relative_date_label.dart';
import './editors/edit_exercise_record_modal.dart';

class ExerciseRecordCard extends StatelessWidget {
  final Units units;
  final ExerciseDto exercise;
  final ExerciseRecordDto record;
  final bool isLoading;

  const ExerciseRecordCard({
    super.key,
    required this.units,
    required this.exercise,
    required this.record,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppCard(
      margin: EdgeInsets.symmetric(vertical: sizes.margins / 2),
      child: Column(
        children: [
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
                      reps: record.reps,
                      weight: record.weight,
                    ),
                    MaxStrengthLabel(
                      units: units,
                      maxStrength: record.maxStrength,
                      fontSize: sizes.subtitleFontSize,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Flexible(
                child: RelativeDateLabel(units: units, date: record.recordDate),
              ),
              SizedBox(width: sizes.halfSpacing),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppEditIconButton(
                    size: AppIconButtonSize.small,
                    isLoading: isLoading,
                    onEdit: () {
                      showAppModal(
                        context: context,
                        builder: (_) => EditExerciseRecordModal(
                          isLoading: isLoading,
                          exercise: exercise,
                          units: units,
                          record: record,
                        ),
                      );
                    },
                  ),
                  AppDeleteIconButton(
                    size: AppIconButtonSize.small,
                    isLoading: isLoading,
                    onDelete: () {
                      showAppConfirmationDialog(
                        context: context,
                        title: "Delete Exercise Record",
                        icon: Icons.delete,
                        content: "Are you sure you want to delete this exercise record?",
                        confirmLabel: "Delete",
                        isDestructive: true,
                        onConfirm: () {
                          context
                              .read<ExerciseRecordCubit>()
                              .deleteExerciseRecord(record.id);
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
