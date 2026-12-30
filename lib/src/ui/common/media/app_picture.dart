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

import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../data/services/storage/local_file_storage_service.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/picture_utils.dart';
import '../../core/design_system/design_system.dart';

class AppPicture extends StatefulWidget {
  final PictureDto? picture;
  final Uint8List? memoryBytes;
  final double aspectRatio;
  final LocalFileStorageService? storageService;
  final BoxFit fit;
  final bool showBorder;
  final bool compactFallback;
  final int? cacheWidth;
  final int? cacheHeight;
  final bool allowNetwork;
  final WidgetBuilder? errorFallbackBuilder;

  const AppPicture({
    super.key,
    required PictureDto this.picture,
    this.aspectRatio = PictureUtils.horizontalAspectRatio,
    this.storageService,
    this.fit = BoxFit.cover,
    this.showBorder = true,
    this.compactFallback = false,
    this.cacheWidth,
    this.cacheHeight,
    this.allowNetwork = true,
    this.errorFallbackBuilder,
  }) : memoryBytes = null;

  const AppPicture.memory({
    super.key,
    required Uint8List this.memoryBytes,
    this.aspectRatio = PictureUtils.horizontalAspectRatio,
    this.fit = BoxFit.cover,
    this.showBorder = true,
    this.compactFallback = false,
    this.cacheWidth,
    this.cacheHeight,
    this.allowNetwork = true,
    this.errorFallbackBuilder,
  }) : picture = null,
       storageService = null;

  /// Returns `true` when [picture] has a non-blank URI.
  static bool hasValidPicture(PictureDto? picture) =>
      picture != null && picture.uri.trim().isNotEmpty;

  /// Returns `true` when [picture] has a non-blank offline (asset/file) URI.
  static bool hasOfflinePicture(PictureDto? picture) =>
      hasValidPicture(picture) && picture!.storage != PictureStorage.network;

  @override
  State<AppPicture> createState() => _AppPictureState();
}

class _AppPictureState extends State<AppPicture> {
  File? _syncLocalFile;
  Future<File?>? _localFileFuture;

  LocalFileStorageService get _storageService =>
      widget.storageService ?? LocalFileStorageService.create();

  @override
  void initState() {
    super.initState();
    _initFileFuture();
  }

  @override
  void didUpdateWidget(covariant AppPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture != widget.picture ||
        oldWidget.storageService != widget.storageService ||
        oldWidget.memoryBytes != widget.memoryBytes) {
      _initFileFuture();
    }
  }

  void _initFileFuture() {
    if (widget.memoryBytes == null &&
        widget.picture?.storage == PictureStorage.files) {
      final syncFile = _storageService.resolvePictureFileSync(
        widget.picture!.uri,
      );
      if (syncFile != null) {
        _syncLocalFile = syncFile;
        _localFileFuture = null;
      } else {
        _syncLocalFile = null;
        _localFileFuture = _resolveExistingFile(widget.picture!.uri);
      }
    } else {
      _syncLocalFile = null;
      _localFileFuture = null;
    }
  }

  Future<File?> _resolveExistingFile(String uri) async {
    final file = await _storageService.resolvePictureFile(uri);
    if (file == null || !await file.exists()) {
      return null;
    }
    return file;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;

    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          border: widget.showBorder
              ? Border.all(color: theme.colorScheme.outlineVariant, width: 0.75)
              : null,
        ),
        child: ClipRect(child: _buildImageContent(context)),
      ),
    );
  }

  Widget _buildImageContent(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    if (widget.memoryBytes != null) {
      return Image.memory(
        widget.memoryBytes!,
        fit: widget.fit,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: widget.cacheWidth,
        cacheHeight: widget.cacheHeight,
        errorBuilder: (_, _, _) => _buildFallback(
          context,
          Icons.broken_image_outlined,
          'Unable to display photo',
        ),
      );
    }

    final picture = widget.picture;
    if (picture == null || picture.uri.trim().isEmpty) {
      return _buildFallback(
        context,
        Icons.image_not_supported_outlined,
        'No photo available',
      );
    }

    switch (picture.storage) {
      case PictureStorage.assets:
        return Image.asset(
          picture.uri,
          fit: widget.fit,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: widget.cacheWidth,
          cacheHeight: widget.cacheHeight,
          errorBuilder: (_, _, _) => _buildFallback(
            context,
            Icons.broken_image_outlined,
            'Asset photo unavailable',
          ),
        );
      case PictureStorage.network:
        if (!widget.allowNetwork) {
          return _buildFallback(
            context,
            Icons.link_off_outlined,
            'Network preview disabled',
          );
        }
        return Image.network(
          picture.uri,
          fit: widget.fit,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: widget.cacheWidth,
          cacheHeight: widget.cacheHeight,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              return child;
            }
            if (MediaQuery.disableAnimationsOf(context)) {
              return Center(
                child: Icon(
                  Icons.image_outlined,
                  size: widget.compactFallback
                      ? sizes.iconSm
                      : sizes.iconXl * 0.65,
                  color: colors.textSubtle,
                ),
              );
            }
            return Center(
              // design-system-allow: network image download progress indicator
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                    : null,
              ),
            );
          },
          errorBuilder: (_, _, _) => _buildFallback(
            context,
            Icons.broken_image_outlined,
            'Could not load photo from URL',
          ),
        );
      case PictureStorage.files:
        if (_syncLocalFile != null) {
          return Image.file(
            _syncLocalFile!,
            fit: widget.fit,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: widget.cacheWidth,
            cacheHeight: widget.cacheHeight,
            errorBuilder: (_, error, _) => error is FileSystemException
                ? _buildFallback(
                    context,
                    Icons.image_not_supported_outlined,
                    'Local photo unavailable',
                  )
                : _buildFallback(
                    context,
                    Icons.broken_image_outlined,
                    'Unable to open local photo',
                  ),
          );
        }
        return FutureBuilder<File?>(
          future: _localFileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: Icon(
                  Icons.image_outlined,
                  size: widget.compactFallback
                      ? sizes.iconSm
                      : sizes.iconXl * 0.65,
                  color: colors.textSubtle,
                ),
              );
            }

            final file = snapshot.data;
            if (file == null) {
              return _buildFallback(
                context,
                Icons.image_not_supported_outlined,
                'Local photo unavailable',
              );
            }

            return Image.file(
              file,
              fit: widget.fit,
              width: double.infinity,
              height: double.infinity,
              cacheWidth: widget.cacheWidth,
              cacheHeight: widget.cacheHeight,
              errorBuilder: (_, _, _) => _buildFallback(
                context,
                Icons.broken_image_outlined,
                'Unable to open local photo',
              ),
            );
          },
        );
    }
  }

  Widget _buildFallback(BuildContext context, IconData icon, String message) {
    final fallbackBuilder = widget.errorFallbackBuilder;
    if (fallbackBuilder != null) {
      return fallbackBuilder(context);
    }

    final sizes = context.appSizes;
    final colors = context.appColors;

    if (widget.compactFallback) {
      return Center(
        child: Icon(icon, size: sizes.iconSm, color: colors.textSubtle),
      );
    }

    return Padding(
      padding: EdgeInsets.all(sizes.padding),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: sizes.iconXl * 0.65, color: colors.textSubtle),
              SizedBox(height: sizes.halfSpacing),
              Text(
                message,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
