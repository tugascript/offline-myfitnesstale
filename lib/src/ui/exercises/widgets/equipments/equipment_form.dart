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

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/services/storage/local_file_storage_service.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../data/utils/picture_utils.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

typedef EquipmentImagePicker = Future<Uint8List?> Function(ImageSource source);
typedef EquipmentPictureEditor = Future<Uint8List?> Function(
  Uint8List rawBytes,
);

enum _PictureSourceMode { none, url, upload }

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
  final TextEditingController _urlController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  late _PictureSourceMode _sourceMode;
  late String _name;
  late EquipmentRarity _rarity;
  PictureDto? _existingLocalPicture;
  Uint8List? _rawPickedBytes;
  Uint8List? _uploadedBytes;
  String? _uploadError;
  bool _isPickingOrEditing = false;
  bool _isSubmitting = false;
  bool _lastNotifiedDirty = false;
  bool _lastNotifiedBusy = false;

  bool get _isInternalBusy => _isPickingOrEditing || _isSubmitting;

  bool get _isBusy => widget.isLoading || _isInternalBusy;

  bool get _isDirty {
    if (_nameController.text != widget.initialName) return true;
    if (_rarity != widget.initialRarity) return true;
    if (_uploadedBytes != null) return true;
    final initialPic = widget.initialPicture;
    if (initialPic == null) {
      return _sourceMode != _PictureSourceMode.none;
    }
    if (initialPic.storage == PictureStorage.network) {
      return _sourceMode != _PictureSourceMode.url ||
          _urlController.text.trim() != initialPic.uri;
    }
    return _sourceMode != _PictureSourceMode.upload ||
        _existingLocalPicture == null;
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

  LocalFileStorageService get _storageService =>
      widget.storageService ?? const LocalFileStorageService();

  @override
  void initState() {
    super.initState();
    _name = widget.initialName;
    _rarity = widget.initialRarity;
    _nameController.text = _name;

    final initialPicture = widget.initialPicture;
    if (initialPicture == null) {
      _sourceMode = _PictureSourceMode.none;
    } else if (initialPicture.storage == PictureStorage.network) {
      _sourceMode = _PictureSourceMode.url;
      _urlController.text = initialPicture.uri;
    } else {
      _sourceMode = _PictureSourceMode.upload;
      _existingLocalPicture = initialPicture;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<Uint8List?> _defaultPickImage(ImageSource source) async {
    final pickedFile = await _imagePicker.pickImage(source: source);
    if (pickedFile == null) return null;
    return pickedFile.readAsBytes();
  }

  Future<Uint8List?> _defaultEditPicture(Uint8List rawBytes) {
    return showPictureEditorDialog(
      context: context,
      imageBytes: rawBytes,
      hintText: 'Only horizontal 4:3 photos are supported. Drag corners to frame the equipment.',
    );
  }

  Future<void> _pickAndEdit(ImageSource source) async {
    if (_isBusy) return;

    setState(() {
      _isPickingOrEditing = true;
      _uploadError = null;
    });
    _notifyStateChanges();

    try {
      final picker = widget.pickImageBytes ?? _defaultPickImage;
      final rawBytes = await picker(source);
      if (!mounted || rawBytes == null) {
        if (mounted) {
          setState(() {
            _isPickingOrEditing = false;
          });
          _notifyStateChanges();
        }
        return;
      }

      final editor = widget.editPictureBytes ?? _defaultEditPicture;
      final croppedBytes = await editor(rawBytes);
      if (!mounted) return;

      setState(() {
        _isPickingOrEditing = false;
        if (croppedBytes != null) {
          _rawPickedBytes = rawBytes;
          _uploadedBytes = croppedBytes;
          _uploadError = null;
        }
      });
      _notifyStateChanges();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPickingOrEditing = false;
        _uploadError = 'Unable to pick or process that photo.';
      });
      _notifyStateChanges();
    }
  }

  Future<void> _recropCurrentPhoto() async {
    if (_isBusy) return;

    Uint8List? sourceBytes = _rawPickedBytes ?? _uploadedBytes;
    if (sourceBytes == null &&
        _existingLocalPicture?.storage == PictureStorage.files) {
      final file = await _storageService.resolvePictureFile(
        _existingLocalPicture!.uri,
      );
      if (file != null && await file.exists()) {
        sourceBytes = await file.readAsBytes();
      }
    }

    if (!mounted || sourceBytes == null) {
      if (mounted) {
        setState(() {
          _uploadError = 'Original photo file could not be opened.';
        });
      }
      return;
    }

    setState(() {
      _isPickingOrEditing = true;
      _uploadError = null;
    });
    _notifyStateChanges();

    try {
      final editor = widget.editPictureBytes ?? _defaultEditPicture;
      final croppedBytes = await editor(sourceBytes);
      if (!mounted) return;

      setState(() {
        _isPickingOrEditing = false;
        if (croppedBytes != null) {
          _rawPickedBytes ??= sourceBytes;
          _uploadedBytes = croppedBytes;
          _uploadError = null;
        }
      });
      _notifyStateChanges();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPickingOrEditing = false;
        _uploadError = 'Unable to edit photo.';
      });
      _notifyStateChanges();
    }
  }

  void _clearUploadedPhoto() {
    setState(() {
      _rawPickedBytes = null;
      _uploadedBytes = null;
      _existingLocalPicture = null;
      _uploadError = null;
      _sourceMode = _PictureSourceMode.none;
    });
    _notifyStateChanges();
  }

  Future<void> _handleSubmit() async {
    if (_isBusy) return;

    final isFormValid = _formKey.currentState!.validate();
    if (_sourceMode == _PictureSourceMode.upload &&
        _uploadedBytes == null &&
        _existingLocalPicture == null) {
      setState(() {
        _uploadError = 'Please upload a 4:3 photo or select None';
      });
      return;
    }

    if (!isFormValid) {
      return;
    }

    _formKey.currentState!.save();

    PictureData? picture;
    Uint8List? uploadedBytes;

    switch (_sourceMode) {
      case _PictureSourceMode.none:
        picture = null;
        uploadedBytes = null;
      case _PictureSourceMode.url:
        picture = PictureData(
          storage: PictureStorage.network,
          uri: _urlController.text.trim(),
        );
        uploadedBytes = null;
      case _PictureSourceMode.upload:
        if (_uploadedBytes != null) {
          picture = null;
          uploadedBytes = _uploadedBytes;
        } else if (_existingLocalPicture != null) {
          picture = PictureData(
            storage: _existingLocalPicture!.storage,
            uri: _existingLocalPicture!.uri,
          );
          uploadedBytes = null;
        }
    }

    setState(() {
      _isSubmitting = true;
    });
    _notifyStateChanges();

    try {
      await widget.onSubmit(
        name: _name.trim(),
        rarity: _rarity,
        picture: picture,
        uploadedPictureBytes: uploadedBytes,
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
    final colors = context.appColors;
    final isBusy = _isBusy;
    final urlText = _urlController.text.trim();
    final hasValidPreviewUrl = PictureUtils.isValidNetworkUrl(urlText);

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
          Text(
            'Photo (Optional, Horizontal 4:3)',
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppSegmentedButton<_PictureSourceMode>(
            showSelectedIcon: false,
            enabled: !isBusy,
            segments: [
              ButtonSegment<_PictureSourceMode>(
                value: _PictureSourceMode.none,
                label: Text(
                  'None',
                  style: TextStyle(fontSize: sizes.smallFontSize),
                ),
                icon: Icon(
                  Icons.hide_image_outlined,
                  size: sizes.compactIconSize,
                ),
              ),
              ButtonSegment<_PictureSourceMode>(
                value: _PictureSourceMode.url,
                label: Text(
                  'URL',
                  style: TextStyle(fontSize: sizes.smallFontSize),
                ),
                icon: Icon(Icons.link, size: sizes.compactIconSize),
              ),
              ButtonSegment<_PictureSourceMode>(
                value: _PictureSourceMode.upload,
                label: Text(
                  'Upload',
                  style: TextStyle(fontSize: sizes.smallFontSize),
                ),
                icon: Icon(
                  Icons.photo_camera_outlined,
                  size: sizes.compactIconSize,
                ),
              ),
            ],
            selected: {_sourceMode},
            onSelectionChanged: (selected) {
              setState(() {
                _sourceMode = selected.first;
                _uploadError = null;
              });
              _notifyStateChanges();
            },
          ),
          if (_sourceMode == _PictureSourceMode.url) ...[
            SizedBox(height: sizes.spacing),
            AppTextFormField(
              filled: true,
              maxLines: 1,
              isLoading: isBusy,
              controller: _urlController,
              keyboardType: TextInputType.url,
              labelText: 'Photo URL',
              hintText: 'https://example.com/equipment.jpg',
              onChanged: (_) {
                setState(() {});
                _notifyStateChanges();
              },
              validator: PictureUtils.validateRequiredUrl,
            ),
            if (hasValidPreviewUrl) ...[
              SizedBox(height: sizes.spacing),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: sizes.buttonSize * 3.2),
                  child: AppPicture(
                    picture: PictureDto(
                      storage: PictureStorage.network,
                      uri: urlText,
                    ),
                  ),
                ),
              ),
            ],
          ],
          if (_sourceMode == _PictureSourceMode.upload) ...[
            SizedBox(height: sizes.spacing),
            AppButtonRow(
              children: [
                AppOutlinedButton(
                  key: const ValueKey('equipment-photo-camera'),
                  isLoading: isBusy,
                  isDense: true,
                  uppercase: false,
                  onPressed: () => _pickAndEdit(ImageSource.camera),
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera',
                ),
                AppOutlinedButton(
                  key: const ValueKey('equipment-photo-gallery'),
                  isLoading: isBusy,
                  isDense: true,
                  uppercase: false,
                  onPressed: () => _pickAndEdit(ImageSource.gallery),
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery',
                ),
              ],
            ),
            if (_uploadedBytes != null) ...[
              SizedBox(height: sizes.spacing),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: sizes.buttonSize * 3.2),
                  child: AppPicture.memory(memoryBytes: _uploadedBytes!),
                ),
              ),
              SizedBox(height: sizes.halfSpacing),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: sizes.halfSpacing,
                runSpacing: sizes.quarterSpacing,
                children: [
                  AppTextButton(
                    key: const ValueKey('equipment-photo-recrop'),
                    isLoading: isBusy,
                    isDense: true,
                    uppercase: false,
                    onPressed: _recropCurrentPhoto,
                    icon: Icons.crop,
                    label: 'Crop 4:3',
                  ),
                  AppTextButton(
                    key: const ValueKey('equipment-photo-remove'),
                    isLoading: isBusy,
                    isDense: true,
                    isDestructive: true,
                    uppercase: false,
                    onPressed: _clearUploadedPhoto,
                    icon: Icons.delete_outline,
                    label: 'Remove',
                  ),
                ],
              ),
            ] else if (_existingLocalPicture != null) ...[
              SizedBox(height: sizes.spacing),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: sizes.buttonSize * 3.2),
                  child: AppPicture(
                    picture: _existingLocalPicture!,
                    storageService: _storageService,
                  ),
                ),
              ),
              SizedBox(height: sizes.halfSpacing),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: sizes.halfSpacing,
                runSpacing: sizes.quarterSpacing,
                children: [
                  if (_existingLocalPicture!.storage == PictureStorage.files)
                    AppTextButton(
                      key: const ValueKey('equipment-photo-recrop'),
                      isLoading: isBusy,
                      isDense: true,
                      uppercase: false,
                      onPressed: _recropCurrentPhoto,
                      icon: Icons.crop,
                      label: 'Crop 4:3',
                    ),
                  AppTextButton(
                    key: const ValueKey('equipment-photo-remove'),
                    isLoading: isBusy,
                    isDense: true,
                    isDestructive: true,
                    uppercase: false,
                    onPressed: _clearUploadedPhoto,
                    icon: Icons.delete_outline,
                    label: 'Remove',
                  ),
                ],
              ),
            ] else ...[
              SizedBox(height: sizes.spacing),
              AppCallout(
                tone: _uploadError != null
                    ? AppCalloutTone.danger
                    : AppCalloutTone.neutral,
                backgroundAlpha: 0.06,
                child: Text(
                  'Pick a photo from your camera or gallery to crop into horizontal 4:3.',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textSubtle,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (_uploadError != null) ...[
              SizedBox(height: sizes.halfSpacing),
              Text(
                _uploadError!,
                style: TextStyle(
                  color: colors.danger,
                  fontSize: sizes.smallFontSize,
                ),
              ),
            ],
          ],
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
