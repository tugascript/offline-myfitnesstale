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

import 'package:crop_your_image/crop_your_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/picture_utils.dart';
import '../../core/design_system/design_system.dart';

typedef PictureTransformCallback = Future<Uint8List> Function(Uint8List bytes);

Future<Uint8List?> showPictureEditorDialog({
  required BuildContext context,
  required Uint8List imageBytes,
  String hintText = 'Only horizontal 4:3 photos are supported. Drag corners to frame the photo.',
  PictureTransformCallback? preparePicture,
  PictureTransformCallback? rotatePicture,
  PictureTransformCallback? compressPicture,
}) {
  return showAppModal<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _PictureEditorDialog(
      imageBytes: imageBytes,
      hintText: hintText,
      preparePicture: preparePicture,
      rotatePicture: rotatePicture,
      compressPicture: compressPicture,
    ),
  );
}

class _PictureEditorDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String hintText;
  final PictureTransformCallback? preparePicture;
  final PictureTransformCallback? rotatePicture;
  final PictureTransformCallback? compressPicture;

  const _PictureEditorDialog({
    required this.imageBytes,
    required this.hintText,
    this.preparePicture,
    this.rotatePicture,
    this.compressPicture,
  });

  @override
  State<_PictureEditorDialog> createState() => _PictureEditorDialogState();
}

class _PictureEditorDialogState extends State<_PictureEditorDialog> {
  bool _isProcessing = false;

  void _popIfCurrent([Uint8List? result]) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.sizeOf(context);
    final maxHeight = (mediaSize.height * 0.72).clamp(280.0, 620.0);
    final maxWidth = (mediaSize.width * 0.92).clamp(280.0, 620.0);

    return PopScope(
      canPop: !_isProcessing,
      child: AppModal(
        title: 'Crop Photo (4:3)',
        scrollable: false,
        canClose: !_isProcessing,
        closeButtonKey: const ValueKey('picture-editor-close'),
        maxWidth: maxWidth,
        child: SizedBox(
          height: maxHeight,
          child: AppPictureEditor(
            imageBytes: widget.imageBytes,
            hintText: widget.hintText,
            showHeader: false,
            preparePicture: widget.preparePicture,
            rotatePicture: widget.rotatePicture,
            compressPicture: widget.compressPicture,
            onProcessingChanged: (processing) {
              if (!mounted || _isProcessing == processing) return;
              setState(() => _isProcessing = processing);
            },
            onCancel: () => _popIfCurrent(),
            onSaved: (compressed) => _popIfCurrent(compressed),
          ),
        ),
      ),
    );
  }
}

class AppPictureEditor extends StatefulWidget {
  final Uint8List imageBytes;
  final ValueChanged<Uint8List> onSaved;
  final VoidCallback onCancel;
  final String hintText;
  final bool showHeader;
  final PictureTransformCallback? preparePicture;
  final PictureTransformCallback? rotatePicture;
  final PictureTransformCallback? compressPicture;
  final ValueChanged<bool>? onProcessingChanged;

  const AppPictureEditor({
    super.key,
    required this.imageBytes,
    required this.onSaved,
    required this.onCancel,
    this.hintText = 'Only horizontal 4:3 photos are supported. Drag corners to frame the photo.',
    this.showHeader = true,
    this.preparePicture,
    this.rotatePicture,
    this.compressPicture,
    this.onProcessingChanged,
  });

  @override
  State<AppPictureEditor> createState() => _AppPictureEditorState();
}

class _AppPictureEditorState extends State<AppPictureEditor> {
  /// Leaves a 5% margin on each edge so corner drag handles remain easy to grab.
  static const double _initialCropRectFraction = 0.9;

  final CropController _cropController = CropController();

  Uint8List? _preparedBytes;
  bool _isPreparing = true;
  bool _isCropReady = false;
  bool _isProcessing = false;
  String? _errorMessage;
  int _prepareGeneration = 0;

  @override
  void initState() {
    super.initState();
    _prepareImage();
  }

  @override
  void didUpdateWidget(covariant AppPictureEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageBytes != widget.imageBytes) {
      final wasProcessing = _isProcessing;
      _prepareGeneration++;
      _isPreparing = true;
      _preparedBytes = null;
      _isCropReady = false;
      _isProcessing = false;
      _errorMessage = null;
      if (wasProcessing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _notifyProcessingChanged(false);
          }
        });
      }
      _prepareImage();
    }
  }

  Future<void> _prepareImage() async {
    final generation = _prepareGeneration;
    try {
      final prepare = widget.preparePicture ?? PictureUtils.prepareForCropping;
      final prepared = await prepare(widget.imageBytes);
      if (!mounted || generation != _prepareGeneration) return;
      setState(() {
        _preparedBytes = prepared;
        _isPreparing = false;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted || generation != _prepareGeneration) return;
      setState(() {
        _isPreparing = false;
        _errorMessage = 'Could not load this image for cropping.';
      });
    }
  }

  void _notifyProcessingChanged(bool value) {
    widget.onProcessingChanged?.call(value);
  }

  Future<void> _rotateImage() async {
    final current = _preparedBytes;
    if (current == null || _isProcessing) return;

    final generation = _prepareGeneration;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    _notifyProcessingChanged(true);

    try {
      final rotate = widget.rotatePicture ?? PictureUtils.rotateClockwise90;
      final rotated = await rotate(current);
      if (!mounted || generation != _prepareGeneration) return;
      setState(() {
        _preparedBytes = rotated;
        _isCropReady = false;
        _isProcessing = false;
      });
      _notifyProcessingChanged(false);
      _cropController.image = rotated;
    } catch (_) {
      if (!mounted || generation != _prepareGeneration) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Failed to rotate image.';
      });
      _notifyProcessingChanged(false);
    }
  }

  void _triggerCrop() {
    if (!_isCropReady || _isProcessing || _preparedBytes == null) {
      return;
    }
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    _notifyProcessingChanged(true);
    _cropController.crop();
  }

  Future<void> _handleCropped(CropResult result) async {
    final generation = _prepareGeneration;
    switch (result) {
      case CropSuccess(:final croppedImage):
        try {
          final compress =
              widget.compressPicture ?? PictureUtils.compressHorizontalPicture;
          final compressed = await compress(croppedImage);
          if (!mounted || generation != _prepareGeneration) return;
          widget.onSaved(compressed);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_isProcessing) return;
            final route = ModalRoute.of(context);
            if (route == null || route.isCurrent) {
              setState(() => _isProcessing = false);
              _notifyProcessingChanged(false);
            }
          });
        } catch (_) {
          if (!mounted || generation != _prepareGeneration) return;
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Failed to compress cropped photo.';
          });
          _notifyProcessingChanged(false);
        }
      case CropFailure():
        if (!mounted || generation != _prepareGeneration) return;
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Failed to crop photo.';
        });
        _notifyProcessingChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: widget.showHeader
                  ? Text(
                      'Crop Photo (4:3)',
                      style: TextStyle(
                        fontSize: sizes.subtitleFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : Text(
                      widget.hintText,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
            ),
            AppIconButton(
              key: const ValueKey('picture-editor-rotate'),
              tooltip: 'Rotate 90°',
              icon: Icons.rotate_right,
              onPressed: (!_isPreparing && _isCropReady && !_isProcessing)
                  ? _rotateImage
                  : null,
            ),
            if (widget.showHeader)
              AppIconButton(
                key: const ValueKey('picture-editor-close'),
                tooltip: 'Cancel',
                icon: Icons.close,
                onPressed: _isProcessing ? null : widget.onCancel,
              ),
          ],
        ),
        if (widget.showHeader)
          Text(
            widget.hintText,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
        SizedBox(height: sizes.spacing),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_isPreparing)
                // design-system-allow: image crop preparing overlay
                const Center(child: CircularProgressIndicator())
              else if (_preparedBytes != null)
                Crop(
                  controller: _cropController,
                  image: _preparedBytes!,
                  aspectRatio: PictureUtils.horizontalAspectRatio,
                  initialRectBuilder: InitialRectBuilder.withSizeAndRatio(
                    size: _initialCropRectFraction,
                    aspectRatio: PictureUtils.horizontalAspectRatio,
                  ),
                  baseColor: theme.scaffoldBackgroundColor,
                  maskColor: colors.scrim.withValues(alpha: 0.55),
                  cornerDotBuilder: (_, _) =>
                      DotControl(color: theme.colorScheme.primary),
                  progressIndicator: const Center(
                    // design-system-allow: crop_your_image internal progress indicator
                    child: CircularProgressIndicator(),
                  ),
                  onStatusChanged: (status) {
                    if (!mounted) return;
                    final ready = status == CropStatus.ready;
                    if (ready != _isCropReady) {
                      setState(() => _isCropReady = ready);
                    }
                  },
                  onCropped: _handleCropped,
                )
              else
                Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    size: sizes.iconXl,
                    color: colors.textSubtle,
                  ),
                ),
              if (_isProcessing)
                ColoredBox(
                  color: colors.scrim.withValues(alpha: 0.45),
                  // design-system-allow: image crop processing overlay
                  child: const Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
        if (_errorMessage != null) ...[
          SizedBox(height: sizes.halfSpacing),
          Text(
            _errorMessage!,
            style: TextStyle(
              color: colors.danger,
              fontSize: sizes.smallFontSize,
            ),
          ),
        ],
        SizedBox(height: sizes.spacing),
        Row(
          children: [
            Expanded(
              child: AppOutlinedButton(
                label: 'CANCEL',
                isDense: true,
                onPressed: _isProcessing ? null : widget.onCancel,
              ),
            ),
            SizedBox(width: sizes.spacing),
            Expanded(
              child: AppElevatedButton(
                isDense: true,
                isLoading: _isProcessing,
                onPressed: (!_isPreparing && _isCropReady && !_isProcessing)
                    ? _triggerCrop
                    : null,
                label: 'SAVE',
                icon: Icons.check,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
