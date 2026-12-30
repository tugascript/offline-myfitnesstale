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

class CreateEquipmentModal extends StatefulWidget {
  final LocalFileStorageService? storageService;
  final EquipmentImagePicker? pickImageBytes;
  final EquipmentPictureEditor? editPictureBytes;
  final bool selectOnCreate;

  const CreateEquipmentModal({
    super.key,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
    this.selectOnCreate = true,
  });

  @override
  State<CreateEquipmentModal> createState() => _CreateEquipmentModalState();
}

class _CreateEquipmentModalState extends State<CreateEquipmentModal> {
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
          title: 'Create Equipment',
          icon: Icons.fitness_center,
          isBusy: isBusy,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          child: EquipmentForm(
            initialName: '',
            isLoading: state.isLoading,
            submitLabel: 'CREATE EQUIPMENT',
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

                  final input = EquipmentInput(
                    name: name,
                    rarity: rarity,
                    picture: Nullable(resolvedPicture),
                  );
                  EquipmentDto? createdDto;
                  bool succeeded;

                  if (widget.selectOnCreate) {
                    succeeded = await cubit.createEquipment(input);
                  } else {
                    createdDto = await cubit.createEquipmentInline(input);
                    succeeded = createdDto != null;
                  }

                  if (!succeeded) {
                    if (newlySavedUri != null) {
                      await resolvedStorage.deletePicture(newlySavedUri);
                    }
                    if (mounted) {
                      setState(() {
                        _errorMessage =
                            cubit.state.error?.description ??
                            'Failed to create equipment';
                      });
                    }
                    return;
                  }

                  if (context.mounted) {
                    if (widget.selectOnCreate) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pop<EquipmentDto?>(createdDto);
                    }
                  }
                },
          ),
        );
      },
    );
  }
}
