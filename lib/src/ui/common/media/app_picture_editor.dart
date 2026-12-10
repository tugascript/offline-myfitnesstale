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
    builder: (dialogContext) {
      final mediaSize = MediaQuery.sizeOf(dialogContext);
      final maxHeight = (mediaSize.height * 0.72).clamp(280.0, 620.0);
      final maxWidth = (mediaSize.width * 0.92).clamp(280.0, 620.0);
      var isProcessing = false;

      void popIfCurrent([Uint8List? result]) {
        if (!dialogContext.mounted) return;
        final route = ModalRoute.of(dialogContext);
        if (route == null || !route.isCurrent) return;
        Navigator.of(dialogContext).pop(result);
      }

      return StatefulBuilder(
        builder: (modalContext, setModalState) => PopScope(
          canPop: !isProcessing,
          child: AppModal(
            title: 'Crop Photo (4:3)',
            scrollable: false,
            canClose: !isProcessing,
            closeButtonKey: const ValueKey('picture-editor-close'),
            maxWidth: maxWidth,
            child: SizedBox(
              height: maxHeight,
              child: AppPictureEditor(
                imageBytes: imageBytes,
                hintText: hintText,
                showHeader: false,
                preparePicture: preparePicture,
                rotatePicture: rotatePicture,
                compressPicture: compressPicture,
                onProcessingChanged: (processing) {
                  if (!modalContext.mounted || isProcessing == processing) {
                    return;
                  }
                  setModalState(() => isProcessing = processing);
                },
                onCancel: () => popIfCurrent(),
                onSaved: (compressed) => popIfCurrent(compressed),
              ),
            ),
          ),
        ),
      );
    },
  );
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
  final CropController _cropController = CropController();

  Uint8List? _preparedBytes;
  bool _isPreparing = true;
  bool _isCropReady = false;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _prepareImage();
  }

  Future<void> _prepareImage() async {
    try {
      final prepare = widget.preparePicture ?? PictureUtils.prepareForCropping;
      final prepared = await prepare(widget.imageBytes);
      if (!mounted) return;
      setState(() {
        _preparedBytes = prepared;
        _isPreparing = false;
        _errorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPreparing = false;
        _errorMessage = 'Could not load this image for cropping.';
      });
    }
  }

  void _setProcessing(bool value) {
    if (_isProcessing == value) return;
    _isProcessing = value;
    widget.onProcessingChanged?.call(value);
  }

  Future<void> _rotateImage() async {
    final current = _preparedBytes;
    if (current == null || _isProcessing) return;

    setState(() {
      _setProcessing(true);
      _errorMessage = null;
    });

    try {
      final rotate = widget.rotatePicture ?? PictureUtils.rotateClockwise90;
      final rotated = await rotate(current);
      if (!mounted) return;
      setState(() {
        _preparedBytes = rotated;
        _isCropReady = false;
        _setProcessing(false);
      });
      _cropController.image = rotated;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _setProcessing(false);
        _errorMessage = 'Failed to rotate image.';
      });
    }
  }

  void _triggerCrop() {
    if (!_isCropReady || _isProcessing || _preparedBytes == null) {
      return;
    }
    setState(() {
      _setProcessing(true);
      _errorMessage = null;
    });
    _cropController.crop();
  }

  Future<void> _handleCropped(CropResult result) async {
    switch (result) {
      case CropSuccess(:final croppedImage):
        try {
          final compress =
              widget.compressPicture ?? PictureUtils.compressHorizontalPicture;
          final compressed = await compress(croppedImage);
          if (!mounted) return;
          widget.onSaved(compressed);
        } catch (_) {
          if (!mounted) return;
          setState(() {
            _setProcessing(false);
            _errorMessage = 'Failed to compress cropped photo.';
          });
        }
      case CropFailure():
        if (!mounted) return;
        setState(() {
          _setProcessing(false);
          _errorMessage = 'Failed to crop photo.';
        });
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
                    size: 0.9,
                    aspectRatio: PictureUtils.horizontalAspectRatio,
                  ),
                  baseColor: theme.scaffoldBackgroundColor,
                  maskColor: Colors.black.withValues(alpha: 0.55),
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
                  color: Colors.black.withValues(alpha: 0.45),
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
                isLoading: _isProcessing,
                onPressed: widget.onCancel,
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
