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
import '../../../../../data/repositories/exercises/inputs/exercise_record_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_record_details.dart';
import '../../../../../data/utils/json_data.dart';
import '../../../../../utils/nullable.dart';
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/widgets/layout/app_modal.dart';
import '../../../view_models/exercise_record_cubit.dart';
import '../../../view_models/states/exercise_record_state.dart';
import './exercise_record_form.dart';

class EditExerciseRecordModal extends StatelessWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;

  final bool isLoading;
  final Units units;
  final ExerciseDto exercise;
  final ExerciseRecordDto record;

  const EditExerciseRecordModal({
    super.key,
    required this.theme,
    required this.sizes,
    required this.isLoading,
    required this.units,
    required this.exercise,
    required this.record,
  });

  @override
  Widget build(BuildContext context) {
    final strengthDetails = record.getDetails<StrengthExerciseRecordDetails>();
    return AppModal(
      theme: theme,
      sizes: sizes,
      child: BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        builder: (context, state) => ExerciseRecordForm(
          theme: theme,
          sizes: sizes,
          isLoading: isLoading || state.isLoading,
          submitLabel: "UPDATE ${exercise.name} RECORD",
          submitIcon: Icons.save,
          units: units,
          exerciseId: exercise.id,
          initialDate: record.recordDate,
          initialWeight: strengthDetails?.weight ?? 0,
          initialReps: strengthDetails?.reps ?? 1,
          onSubmit:
              ({
                required int exerciseId,
                required int weight,
                required int reps,
                required DateTime date,
              }) async {
                final existingPicture = record.picture;
                final existingVideo = record.video;
                final updated = await context
                    .read<ExerciseRecordCubit>()
                    .updateExerciseRecord(
                      record.id,
                      ExerciseRecordInput(
                        exerciseId: exerciseId,
                        details: StrengthExerciseRecordDetails.create(
                          weight: weight,
                          reps: reps,
                        ),
                        recordDate: date,
                        picture: Nullable(
                          existingPicture != null
                              ? PictureData(
                                  uri: existingPicture.uri,
                                  storage: existingPicture.storage,
                                )
                              : null,
                        ),
                        video: Nullable(
                          existingVideo != null
                              ? VideoData(
                                  uri: existingVideo.uri,
                                  platform: existingVideo.platform,
                                )
                              : null,
                        ),
                      ),
                    );
                if (updated && context.mounted) {
                  Navigator.pop(context);
                }
              },
        ),
      ),
    );
  }
}
