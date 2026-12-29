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

import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../data/services/storage/local_file_storage_service.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../data/utils/picture_utils.dart';
import '../../core/design_system/design_system.dart';
import 'app_picture.dart';
import 'app_picture_editor.dart';

typedef EntityImagePicker = Future<Uint8List?> Function(ImageSource source);
typedef EntityPictureEditor = Future<Uint8List?> Function(Uint8List rawBytes);

enum EntityPictureSourceMode { none, url, upload }

/// Immutable picture selection emitted by [EntityPictureFormField].
@immutable
final class EntityPictureSelection extends Equatable {
  final EntityPictureSourceMode mode;
  final PictureData? picture;
  final Uint8List? uploadedBytes;
  final String? validationError;

  const EntityPictureSelection({
    required this.mode,
    this.picture,
    this.uploadedBytes,
    this.validationError,
  });

  const EntityPictureSelection.none()
    : mode = EntityPictureSourceMode.none,
      picture = null,
      uploadedBytes = null,
      validationError = null;

  factory EntityPictureSelection.fromPicture(PictureDto? picture) {
    if (picture == null) {
      return const EntityPictureSelection.none();
    }
    return EntityPictureSelection(
      mode: picture.storage == PictureStorage.network
          ? EntityPictureSourceMode.url
          : EntityPictureSourceMode.upload,
      picture: picture.toModel(),
    );
  }

  bool get hasUpload => uploadedBytes != null;
  bool get isValid => validationError == null;

  @override
  List<Object?> get props => [mode, picture, uploadedBytes, validationError];
}

/// Shared None / URL / Upload+Crop (4:3) picture input field used across
/// Equipment, Exercise, Workout, and Workout Plan editors.
class EntityPictureFormField extends StatefulWidget {
  final String keyPrefix;
  final String label;
  final String urlHintText;
  final String cropHintText;
  final PictureDto? initialPicture;
  final int resetToken;
  final LocalFileStorageService? storageService;
  final EntityImagePicker? pickImageBytes;
  final EntityPictureEditor? editPictureBytes;
  final ValueChanged<EntityPictureSelection> onChanged;
  final ValueChanged<bool>? onBusyChanged;
  final bool enabled;
  final String? errorText;

  const EntityPictureFormField({
    super.key,
    this.keyPrefix = 'entity-photo',
    this.label = 'Photo',
    this.urlHintText = 'https://example.com/photo.jpg',
    this.cropHintText = 'Only horizontal 4:3 photos are supported. Drag corners to frame the photo.',
    this.initialPicture,
    this.resetToken = 0,
    this.storageService,
    this.pickImageBytes,
    this.editPictureBytes,
    required this.onChanged,
    this.onBusyChanged,
    this.enabled = true,
    this.errorText,
  });

  @override
  State<EntityPictureFormField> createState() => EntityPictureFormFieldState();
}

class EntityPictureFormFieldState extends State<EntityPictureFormField> {
  final TextEditingController _urlController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  Timer? _urlPreviewDebounce;
  String _debouncedPreviewUrl = '';

  late EntityPictureSourceMode _sourceMode;
  PictureDto? _existingLocalPicture;
  Uint8List? _rawPickedBytes;
  Uint8List? _uploadedBytes;
  String? _uploadError;
  bool _isPickingOrEditing = false;
  bool _lastNotifiedBusy = false;

  LocalFileStorageService get _storageService =>
      widget.storageService ?? const LocalFileStorageService();

  bool get _isBusy => !widget.enabled || _isPickingOrEditing;

  @override
  void initState() {
    super.initState();
    _initFromWidget();
  }

  void _initFromWidget() {
    _urlPreviewDebounce?.cancel();
    _uploadedBytes = null;
    _rawPickedBytes = null;
    final initialPicture = widget.initialPicture;
    if (initialPicture == null) {
      _sourceMode = EntityPictureSourceMode.none;
      _existingLocalPicture = null;
      _debouncedPreviewUrl = '';
    } else if (initialPicture.storage == PictureStorage.network) {
      _sourceMode = EntityPictureSourceMode.url;
      _urlController.text = initialPicture.uri;
      _debouncedPreviewUrl = initialPicture.uri;
      _existingLocalPicture = null;
    } else {
      _sourceMode = EntityPictureSourceMode.upload;
      _existingLocalPicture = initialPicture;
      _debouncedPreviewUrl = '';
    }
  }

  @override
  void didUpdateWidget(covariant EntityPictureFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPicture != widget.initialPicture ||
        oldWidget.resetToken != widget.resetToken) {
      _urlController.clear();
      _uploadError = null;
      _initFromWidget();
    }
  }

  @override
  void dispose() {
    _urlPreviewDebounce?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  EntityPictureSelection buildSelection({bool requireUpload = false}) {
    switch (_sourceMode) {
      case EntityPictureSourceMode.none:
        return const EntityPictureSelection.none();
      case EntityPictureSourceMode.url:
        final trimmed = _urlController.text.trim();
        final err = PictureUtils.validateRequiredUrl(trimmed);
        return EntityPictureSelection(
          mode: EntityPictureSourceMode.url,
          picture: err == null
              ? PictureData(storage: PictureStorage.network, uri: trimmed)
              : null,
          validationError: err,
        );
      case EntityPictureSourceMode.upload:
        if (_uploadedBytes != null) {
          return EntityPictureSelection(
            mode: EntityPictureSourceMode.upload,
            uploadedBytes: _uploadedBytes,
          );
        }
        if (_existingLocalPicture != null) {
          return EntityPictureSelection(
            mode: EntityPictureSourceMode.upload,
            picture: PictureData(
              storage: _existingLocalPicture!.storage,
              uri: _existingLocalPicture!.uri,
            ),
          );
        }
        return EntityPictureSelection(
          mode: EntityPictureSourceMode.upload,
          validationError: requireUpload
              ? 'Please upload a 4:3 photo or select None'
              : null,
        );
    }
  }

  /// Validates the upload/URL selection and surfaces any upload error inline.
  bool validateSelection() {
    final selection = buildSelection(requireUpload: true);
    if (_sourceMode == EntityPictureSourceMode.upload &&
        selection.validationError != null) {
      setState(() {
        _uploadError = selection.validationError;
      });
      return false;
    }
    return selection.isValid;
  }

  void _emitChanged() {
    widget.onChanged(buildSelection());
    if (_isPickingOrEditing != _lastNotifiedBusy) {
      _lastNotifiedBusy = _isPickingOrEditing;
      widget.onBusyChanged?.call(_isPickingOrEditing);
    }
  }

  Future<Uint8List?> _defaultPickImage(ImageSource source) async {
    final pickedFile = await _imagePicker.pickImage(
      source: source,
      maxWidth: PictureUtils.defaultEditorMaxDimension.toDouble(),
      maxHeight: PictureUtils.defaultEditorMaxDimension.toDouble(),
    );
    if (pickedFile == null) return null;
    return pickedFile.readAsBytes();
  }

  Future<Uint8List?> _defaultEditPicture(Uint8List rawBytes) {
    return showPictureEditorDialog(
      context: context,
      imageBytes: rawBytes,
      hintText: widget.cropHintText,
    );
  }

  void _setBusy(bool busy, {String? uploadError, bool clearError = false}) {
    setState(() {
      _isPickingOrEditing = busy;
      if (clearError) {
        _uploadError = null;
      } else if (uploadError != null) {
        _uploadError = uploadError;
      }
    });
    _emitChanged();
  }

  Future<void> _editAndApplyBytes(
    Uint8List sourceBytes, {
    required String errorMessage,
    required bool replaceRaw,
  }) async {
    try {
      final editor = widget.editPictureBytes ?? _defaultEditPicture;
      final croppedBytes = await editor(sourceBytes);
      if (!mounted) return;

      setState(() {
        _isPickingOrEditing = false;
        if (croppedBytes != null) {
          if (replaceRaw) {
            _rawPickedBytes = sourceBytes;
          } else {
            _rawPickedBytes ??= sourceBytes;
          }
          _uploadedBytes = croppedBytes;
          _uploadError = null;
        }
      });
      _emitChanged();
    } catch (_) {
      if (!mounted) return;
      _setBusy(false, uploadError: errorMessage);
    }
  }

  Future<void> _pickAndEdit(ImageSource source) async {
    if (_isBusy) return;
    _setBusy(true, clearError: true);

    try {
      final picker = widget.pickImageBytes ?? _defaultPickImage;
      final rawBytes = await picker(source);
      if (!mounted) return;
      if (rawBytes == null) {
        _setBusy(false);
        return;
      }
      await _editAndApplyBytes(
        rawBytes,
        errorMessage: 'Unable to pick or process that photo.',
        replaceRaw: true,
      );
    } catch (_) {
      if (!mounted) return;
      _setBusy(false, uploadError: 'Unable to pick or process that photo.');
    }
  }

  Future<void> _recropCurrentPhoto() async {
    if (_isBusy) return;
    _setBusy(true, clearError: true);

    Uint8List? sourceBytes = _rawPickedBytes ?? _uploadedBytes;
    if (sourceBytes == null &&
        _existingLocalPicture?.storage == PictureStorage.files) {
      try {
        final file = await _storageService.resolvePictureFile(
          _existingLocalPicture!.uri,
        );
        if (file != null && await file.exists()) {
          sourceBytes = await file.readAsBytes();
        }
      } catch (_) {
        sourceBytes = null;
      }
    }

    if (!mounted) return;
    if (sourceBytes == null) {
      _setBusy(false, uploadError: 'Original photo file could not be opened.');
      return;
    }

    await _editAndApplyBytes(
      sourceBytes,
      errorMessage: 'Unable to edit photo.',
      replaceRaw: false,
    );
  }

  Widget _buildConstrainedPreview(AppSizes sizes, Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: sizes.buttonSize * 3.2),
        child: child,
      ),
    );
  }

  Widget _buildUploadPreview(
    AppSizes sizes, {
    required bool isBusy,
    required Widget preview,
    required bool canRecrop,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildConstrainedPreview(sizes, preview),
        SizedBox(height: sizes.halfSpacing),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          children: [
            if (canRecrop)
              AppTextButton(
                key: ValueKey('${widget.keyPrefix}-recrop'),
                isLoading: isBusy,
                isDense: true,
                uppercase: false,
                onPressed: _recropCurrentPhoto,
                icon: Icons.crop,
                label: 'Crop 4:3',
              ),
            AppTextButton(
              key: ValueKey('${widget.keyPrefix}-remove'),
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
      ],
    );
  }

  void _clearCachedUploadSelection() {
    _rawPickedBytes = null;
    _uploadedBytes = null;
    _existingLocalPicture = null;
  }

  void _clearUploadedPhoto() {
    setState(() {
      _clearCachedUploadSelection();
      _uploadError = null;
      _sourceMode = EntityPictureSourceMode.none;
    });
    _emitChanged();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isBusy = _isBusy;
    final urlText = _debouncedPreviewUrl;
    final hasValidPreviewUrl =
        _sourceMode == EntityPictureSourceMode.url &&
        PictureUtils.isValidNetworkUrl(urlText);
    final effectiveError = _uploadError ?? widget.errorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            fontWeight: FontWeight.w600,
            color: colors.textMuted,
          ),
        ),
        SizedBox(height: sizes.halfSpacing),
        AppSegmentedButton<EntityPictureSourceMode>(
          segments: [
            ButtonSegment<EntityPictureSourceMode>(
              value: EntityPictureSourceMode.none,
              label: Text(
                'None',
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
              icon: Icon(Icons.block, size: sizes.compactIconSize),
            ),
            ButtonSegment<EntityPictureSourceMode>(
              value: EntityPictureSourceMode.url,
              label: Text(
                'URL',
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
              icon: Icon(Icons.link, size: sizes.compactIconSize),
            ),
            ButtonSegment<EntityPictureSourceMode>(
              value: EntityPictureSourceMode.upload,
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
          onSelectionChanged: isBusy
              ? (_) {}
              : (selected) {
                  final nextMode = selected.first;
                  setState(() {
                    _sourceMode = nextMode;
                    _uploadError = null;
                    if (nextMode == EntityPictureSourceMode.none ||
                        (nextMode == EntityPictureSourceMode.url &&
                            PictureUtils.isValidNetworkUrl(
                              _urlController.text.trim(),
                            ))) {
                      _clearCachedUploadSelection();
                    }
                  });
                  _emitChanged();
                },
        ),
        if (_sourceMode == EntityPictureSourceMode.url) ...[
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            filled: true,
            maxLines: 1,
            isLoading: isBusy,
            controller: _urlController,
            keyboardType: TextInputType.url,
            labelText: 'Photo URL',
            hintText: widget.urlHintText,
            onChanged: (value) {
              if (PictureUtils.isValidNetworkUrl(value.trim())) {
                _clearCachedUploadSelection();
              }
              _emitChanged();
              _urlPreviewDebounce?.cancel();
              _urlPreviewDebounce = Timer(
                const Duration(milliseconds: 350),
                () {
                  if (!mounted) return;
                  setState(() {
                    _debouncedPreviewUrl = value.trim();
                  });
                },
              );
            },
            validator: PictureUtils.validateRequiredUrl,
          ),
          if (hasValidPreviewUrl) ...[
            SizedBox(height: sizes.spacing),
            _buildConstrainedPreview(
              sizes,
              AppPicture(
                picture: PictureDto(
                  storage: PictureStorage.network,
                  uri: urlText,
                ),
              ),
            ),
          ],
        ],
        if (_sourceMode == EntityPictureSourceMode.upload) ...[
          SizedBox(height: sizes.spacing),
          AppButtonRow(
            children: [
              AppOutlinedButton(
                key: ValueKey('${widget.keyPrefix}-camera'),
                isLoading: isBusy,
                isDense: true,
                uppercase: false,
                onPressed: () => _pickAndEdit(ImageSource.camera),
                icon: Icons.camera_alt_outlined,
                label: 'Camera',
              ),
              AppOutlinedButton(
                key: ValueKey('${widget.keyPrefix}-gallery'),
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
            _buildUploadPreview(
              sizes,
              isBusy: isBusy,
              preview: AppPicture.memory(memoryBytes: _uploadedBytes!),
              canRecrop: true,
            ),
          ] else if (_existingLocalPicture != null) ...[
            SizedBox(height: sizes.spacing),
            _buildUploadPreview(
              sizes,
              isBusy: isBusy,
              preview: AppPicture(
                picture: _existingLocalPicture!,
                storageService: _storageService,
              ),
              canRecrop: _existingLocalPicture!.storage == PictureStorage.files,
            ),
          ] else ...[
            SizedBox(height: sizes.spacing),
            AppCallout(
              tone: effectiveError != null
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
          if (effectiveError != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              effectiveError,
              style: TextStyle(
                color: colors.danger,
                fontSize: sizes.smallFontSize,
              ),
            ),
          ],
        ],
      ],
    );
  }
}
