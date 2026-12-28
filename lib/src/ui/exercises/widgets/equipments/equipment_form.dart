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

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

typedef EquipmentImagePicker = EntityImagePicker;
typedef EquipmentPictureEditor = EntityPictureEditor;

class EquipmentForm extends StatefulWidget {
  final String initialName;
  final EquipmentRarity initialRarity;
  final PictureDto? initialPicture;
  final bool isLoading;
  final String submitLabel;
  final IconData? submitIcon;
  final LocalFileStorageService? storageService;
  final EquipmentImagePicker? pickImageBytes;
  final EquipmentPictureEditor? editPictureBytes;
  final ValueChanged<bool>? onDirtyChanged;
  final ValueChanged<bool>? onBusyChanged;
  final FutureOr<void> Function({
    required String name,
    required EquipmentRarity rarity,
    required PictureData? picture,
    required Uint8List? uploadedPictureBytes,
  })
  onSubmit;

  const EquipmentForm({
    super.key,
    required this.initialName,
    this.initialRarity = EquipmentRarity.common,
    this.initialPicture,
    required this.isLoading,
    required this.submitLabel,
    this.submitIcon,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
    this.onDirtyChanged,
    this.onBusyChanged,
    required this.onSubmit,
  });

  @override
  State<EquipmentForm> createState() => _EquipmentFormState();
}

class _EquipmentFormState extends State<EquipmentForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();

  late String _name;
  late EquipmentRarity _rarity;
  late EntityPictureSelection _pictureSelection;
  String? _pictureError;
  bool _isPictureBusy = false;
  bool _isSubmitting = false;
  bool _lastNotifiedDirty = false;
  bool _lastNotifiedBusy = false;

  bool get _isInternalBusy => _isPictureBusy || _isSubmitting;

  bool get _isBusy => widget.isLoading || _isInternalBusy;

  bool get _isDirty {
    if (_nameController.text != widget.initialName) return true;
    if (_rarity != widget.initialRarity) return true;
    if (_pictureSelection.uploadedBytes != null) return true;
    final initialPic = widget.initialPicture;
    final currentPic = _pictureSelection.picture;
    if (initialPic == null) {
      return _pictureSelection.mode != EntityPictureSourceMode.none;
    }
    if (currentPic == null) return true;
    return currentPic.storage != initialPic.storage ||
        currentPic.uri != initialPic.uri;
  }

  void _notifyStateChanges() {
    final dirty = _isDirty;
    if (dirty != _lastNotifiedDirty) {
      _lastNotifiedDirty = dirty;
      widget.onDirtyChanged?.call(dirty);
    }
    final busy = _isInternalBusy;
    if (busy != _lastNotifiedBusy) {
      _lastNotifiedBusy = busy;
      widget.onBusyChanged?.call(busy);
    }
  }

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _rarity = widget.initialRarity;
    _nameController.text = _name;

    final initialPicture = widget.initialPicture;
    if (initialPicture == null) {
      _pictureSelection = const EntityPictureSelection.none();
    } else if (initialPicture.storage == PictureStorage.network) {
      _pictureSelection = EntityPictureSelection(
        mode: EntityPictureSourceMode.url,
        picture: PictureData(
          storage: initialPicture.storage,
          uri: initialPicture.uri,
        ),
      );
    } else {
      _pictureSelection = EntityPictureSelection(
        mode: EntityPictureSourceMode.upload,
        picture: PictureData(
          storage: initialPicture.storage,
          uri: initialPicture.uri,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isBusy) return;

    final isFormValid = _formKey.currentState!.validate();
    if (!_pictureSelection.isValid) {
      setState(() {
        _pictureError = _pictureSelection.validationError;
      });
      return;
    }

    if (!isFormValid) {
      return;
    }

    _formKey.currentState!.save();

    setState(() {
      _isSubmitting = true;
    });
    _notifyStateChanges();

    try {
      await widget.onSubmit(
        name: _name.trim(),
        rarity: _rarity,
        picture: _pictureSelection.picture,
        uploadedPictureBytes: _pictureSelection.uploadedBytes,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
        _notifyStateChanges();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isBusy = _isBusy;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextFormField(
            filled: true,
            maxLines: 1,
            isLoading: isBusy,
            controller: _nameController,
            labelText: 'Name',
            hintText: 'Enter equipment name',
            onChanged: (value) {
              setState(() {
                _name = value;
              });
              _notifyStateChanges();
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _name = value;
                });
              }
            },
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a name';
              }
              return null;
            },
          ),
          SizedBox(height: sizes.spacing),
          AppDropdown<EquipmentRarity>(
            isLoading: isBusy,
            value: _rarity,
            filled: true,
            emptyLabel: 'Rarity',
            labelText: 'Rarity',
            showEmptyValue: false,
            items: EquipmentRarity.values,
            labelBuilder: EnumDisplayNames.getEquipmentRarityDisplayName,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _rarity = value;
                });
                _notifyStateChanges();
              }
            },
            onSaved: (value) {
              if (value != null) {
                setState(() {
                  _rarity = value;
                });
              }
            },
          ),
          SizedBox(height: sizes.spacing),
          EntityPictureFormField(
            keyPrefix: 'equipment-photo',
            label: 'Photo (Optional, Horizontal 4:3)',
            urlHintText: 'https://example.com/equipment.jpg',
            cropHintText: 'Only horizontal 4:3 photos are supported. Drag corners to frame the equipment.',
            initialPicture: widget.initialPicture,
            storageService: widget.storageService,
            pickImageBytes: widget.pickImageBytes,
            editPictureBytes: widget.editPictureBytes,
            enabled: !isBusy,
            errorText: _pictureError,
            onBusyChanged: (busy) {
              if (!mounted || _isPictureBusy == busy) return;
              setState(() => _isPictureBusy = busy);
              _notifyStateChanges();
            },
            onChanged: (selection) {
              setState(() {
                _pictureSelection = selection;
                _pictureError = null;
              });
              _notifyStateChanges();
            },
          ),
          SizedBox(height: sizes.spacing),
          AppElevatedButton(
            isLoading: isBusy,
            onPressed: _handleSubmit,
            label: widget.submitLabel,
            icon: widget.submitIcon ?? Icons.add,
          ),
        ],
      ),
    );
  }
}
