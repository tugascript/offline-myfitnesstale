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
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../view_models/exercise_record_cubit.dart';
import '../../exercise_record_reps.dart';
import '../../max_strength_label.dart';
import '../../relative_date_label.dart';
import './edit_exercise_record_modal.dart';

class ExerciseRecordPointDetailsModal extends StatelessWidget {
  final BuildContext parentContext;
  final Units units;
  final ExerciseDto exercise;
  final ExerciseRecordDto record;
  final bool isLoading;

  const ExerciseRecordPointDetailsModal({
    super.key,
    required this.parentContext,
    required this.units,
    required this.exercise,
    required this.record,
    required this.isLoading,
  });

  static Future<void> show({
    required BuildContext context,
    required Units units,
    required ExerciseRecordDto record,
    required ExerciseDto exercise,
    required bool isLoading,
  }) {
    final parentContext = context;
    return showAppModal(
      context: context,
      builder: (_) => ExerciseRecordPointDetailsModal(
        parentContext: parentContext,
        isLoading: isLoading,
        units: units,
        record: record,
        exercise: exercise,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return ChartPointDetailsModal(
      title: '${exercise.name} Record',
      icon: Icons.trending_up,
      isLoading: isLoading,
      details: [
        Align(
          alignment: Alignment.centerLeft,
          child: MaxStrengthLabel(
            units: units,
            maxStrength: record.maxStrength,
            fontSize: sizes.subtitleFontSize,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: ExerciseRecordReps(
            units: units,
            reps: record.reps,
            weight: record.weight,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: RelativeDateLabel(
            units: units,
            date: record.recordDate,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
      onEdit: () {
        Navigator.of(context).pop();
        showAppModal(
          context: parentContext,
          builder: (_) => EditExerciseRecordModal(
            isLoading: isLoading,
            units: units,
            exercise: exercise,
            record: record,
          ),
        );
      },
      onDelete: () {
        final cubit = parentContext.read<ExerciseRecordCubit>();
        Navigator.of(context).pop();
        showAppConfirmationDialog(
          context: parentContext,
          title: "Delete Exercise Record",
          icon: Icons.delete,
          content: "Are you sure you want to delete this exercise record?",
          confirmLabel: "Delete",
          isDestructive: true,
          onConfirm: () {
            cubit.deleteExerciseRecord(record.id);
          },
        );
      },
    );
  }
}
