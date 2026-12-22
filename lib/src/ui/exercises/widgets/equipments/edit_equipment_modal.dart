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

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/repositories/exercises/inputs/equipment_input.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../utils/nullable.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_cubit.dart';
import '../../view_models/states/exercise_state.dart';
import 'equipment_form.dart';

class EditEquipmentModal extends StatefulWidget {
  final EquipmentDto equipment;
  final LocalFileStorageService? storageService;
  final EquipmentImagePicker? pickImageBytes;
  final EquipmentPictureEditor? editPictureBytes;

  const EditEquipmentModal({
    super.key,
    required this.equipment,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
  });

  @override
  State<EditEquipmentModal> createState() => _EditEquipmentModalState();
}

class _EditEquipmentModalState extends State<EditEquipmentModal> {
  bool _isDirty = false;
  bool _isFormBusy = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final resolvedStorage =
        widget.storageService ?? const LocalFileStorageService();

    return BlocBuilder<ExerciseCubit, ExerciseState>(
      builder: (context, state) {
        final isBusy = state.isLoading || _isFormBusy;

        return AppGuardedModal(
          title: 'Edit Equipment',
          icon: Icons.build_outlined,
          isBusy: isBusy,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          child: EquipmentForm(
            initialName: widget.equipment.name,
            initialRarity: widget.equipment.rarity,
            initialPicture: widget.equipment.picture,
            isLoading: state.isLoading,
            submitLabel: 'UPDATE EQUIPMENT',
            submitIcon: Icons.save,
            storageService: resolvedStorage,
            pickImageBytes: widget.pickImageBytes,
            editPictureBytes: widget.editPictureBytes,
            onDirtyChanged: (dirty) {
              if (mounted && _isDirty != dirty) {
                setState(() => _isDirty = dirty);
              }
            },
            onBusyChanged: (busy) {
              if (mounted && _isFormBusy != busy) {
                setState(() => _isFormBusy = busy);
              }
            },
            onSubmit:
                ({
                  required name,
                  required rarity,
                  required picture,
                  required uploadedPictureBytes,
                }) async {
                  if (_errorMessage != null) {
                    setState(() => _errorMessage = null);
                  }
                  final cubit = context.read<ExerciseCubit>();
                  final existingPicture = widget.equipment.picture;
                  String? newlySavedUri;
                  var resolvedPicture = picture;

                  if (uploadedPictureBytes != null) {
                    try {
                      newlySavedUri = await resolvedStorage.savePictureBytes(
                        uploadedPictureBytes,
                        prefix: 'equipment',
                      );
                    } catch (_) {
                      if (mounted) {
                        setState(() {
                          _errorMessage = 'Failed to save equipment photo';
                        });
                      }
                      return;
                    }
                    resolvedPicture = PictureData(
                      storage: PictureStorage.files,
                      uri: newlySavedUri,
                    );
                  }

                  final updated = await cubit.updateEquipment(
                    widget.equipment.id,
                    EquipmentInput(
                      name: name,
                      rarity: rarity,
                      picture: Nullable(resolvedPicture),
                      isFavorite: widget.equipment.isFavorite,
                    ),
                  );

                  if (!updated) {
                    if (newlySavedUri != null) {
                      await resolvedStorage.deletePicture(newlySavedUri);
                    }
                    if (mounted) {
                      setState(() {
                        _errorMessage =
                            cubit.state.error?.description ??
                            'Failed to update equipment';
                      });
                    }
                    return;
                  }

                  if (existingPicture != null &&
                      existingPicture.storage == PictureStorage.files &&
                      (resolvedPicture == null ||
                          resolvedPicture.storage != PictureStorage.files ||
                          resolvedPicture.uri != existingPicture.uri)) {
                    await resolvedStorage.deletePicture(existingPicture.uri);
                  }

                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        );
      },
    );
  }
}
