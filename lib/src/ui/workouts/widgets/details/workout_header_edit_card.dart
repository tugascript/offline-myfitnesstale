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

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../common/common.dart';
import './workout_base_form.dart';

class WorkoutHeaderEditCard extends StatelessWidget {
  final WorkoutDto workout;
  final bool isLoading;
  final LocalFileStorageService? storageService;
  final EntityImagePicker? pickImageBytes;
  final EntityPictureEditor? editPictureBytes;
  final VoidCallback onCancel;
  final void Function({
    required String name,
    required bool isFavorite,
    required Difficulty difficulty,
    required EditorType editorType,
    String? description,
    PictureData? picture,
    Uint8List? uploadedPictureBytes,
  })
  onSubmit;

  const WorkoutHeaderEditCard({
    super.key,
    required this.workout,
    required this.isLoading,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
    required this.onCancel,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return EntityHeaderEditCard(
      isLoading: isLoading,
      onCancel: onCancel,
      child: WorkoutBaseForm(
        isLoading: isLoading,
        isEditing: true,
        submitLabel: 'UPDATE WORKOUT',
        initialName: workout.name,
        initialIsFavorite: workout.isFavorite,
        initialDifficulty: workout.difficulty,
        initialEditorType: workout.editorType,
        initialDescription: workout.description,
        initialPicture: workout.picture,
        storageService: storageService,
        pickImageBytes: pickImageBytes,
        editPictureBytes: editPictureBytes,
        onSubmit: onSubmit,
      ),
    );
  }
}
