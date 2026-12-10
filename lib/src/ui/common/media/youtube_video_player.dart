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

import 'package:material_ui/material_ui.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../../../data/utils/youtube_video_utils.dart';
import '../../core/design_system/design_system.dart';

class YoutubeVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final double aspectRatio;
  final bool autoPlay;

  const YoutubeVideoPlayer({
    super.key,
    required this.videoUrl,
    this.aspectRatio = 16 / 9,
    this.autoPlay = false,
  });

  @override
  State<YoutubeVideoPlayer> createState() => _YoutubeVideoPlayerState();
}

class _YoutubeVideoPlayerState extends State<YoutubeVideoPlayer> {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  String? _videoId;
  bool _hasLoadError = false;

  @override
  void initState() {
    super.initState();
    _initForUrl(widget.videoUrl);
  }

  void _initForUrl(String url) {
    _videoId = YoutubeVideoUtils.extractVideoId(url);
    _hasLoadError = false;
    if (_videoId == null) return;

    final controller = YoutubePlayerController(
      key: _videoId,
      params: const YoutubePlayerParams(showFullscreenButton: true),
      onLoadError: (_) {
        if (mounted && !_hasLoadError) {
          setState(() => _hasLoadError = true);
        }
      },
    );

    _playerSub = controller.stream.listen((value) {
      if ((value.hasError || value.loadError != null) &&
          mounted &&
          !_hasLoadError) {
        setState(() => _hasLoadError = true);
      }
    });

    if (widget.autoPlay) {
      controller.loadVideoById(videoId: _videoId!);
    } else {
      controller.cueVideoById(videoId: _videoId!);
    }

    _controller = controller;
  }

  void _disposeController() {
    unawaited(_playerSub?.cancel());
    _playerSub = null;
    _controller?.close();
    _controller = null;
  }

  @override
  void didUpdateWidget(covariant YoutubeVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl == widget.videoUrl) return;

    final nextId = YoutubeVideoUtils.extractVideoId(widget.videoUrl);
    if (nextId == _videoId) return;

    final hadError = _hasLoadError;
    _videoId = nextId;
    _hasLoadError = false;

    if (nextId == null) {
      _disposeController();
      return;
    }

    if (_controller != null &&
        !hadError &&
        _controller!.value.loadError == null &&
        !_controller!.value.hasError) {
      if (widget.autoPlay) {
        _controller!.loadVideoById(videoId: nextId);
      } else {
        _controller!.cueVideoById(videoId: nextId);
      }
    } else {
      _disposeController();
      _initForUrl(widget.videoUrl);
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _retry() {
    final id = _videoId;
    if (id == null) return;
    _disposeController();
    setState(() => _initForUrl(widget.videoUrl));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    if (_videoId == null || _controller == null || _hasLoadError) {
      final isInvalid = _videoId == null;
      return AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: Container(
          color: colors.surfaceVariant,
          padding: EdgeInsets.all(sizes.padding),
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isInvalid ? Icons.link_off : Icons.wifi_off,
                    size: sizes.iconXl * 0.75,
                    color: colors.textSubtle,
                  ),
                  SizedBox(height: sizes.halfSpacing),
                  Text(
                    isInvalid
                        ? 'Invalid YouTube video URL'
                        : 'Unable to load YouTube video',
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      color: colors.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (!isInvalid) ...[
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      label: 'Retry',
                      icon: Icons.refresh,
                      isDense: true,
                      uppercase: false,
                      onPressed: _retry,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final existingExtensions = theme.extensions.values.where(
      (ext) => ext is! YoutubePlayerTheme,
    );

    return Theme(
      data: theme.copyWith(
        extensions: [
          ...existingExtensions,
          YoutubePlayerTheme(
            progressBarActiveColor: theme.colorScheme.primary,
            progressBarBufferedColor: theme.colorScheme.secondary.withValues(
              alpha: 0.4,
            ),
          ),
        ],
      ),
      child: YoutubePlayer(
        controller: _controller!,
        aspectRatio: widget.aspectRatio,
      ),
    );
  }
}
