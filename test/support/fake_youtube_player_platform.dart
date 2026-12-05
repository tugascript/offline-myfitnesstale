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

// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:youtube_player_platform_interface/youtube_player_platform_interface.dart';

FakeYoutubePlayerPlatform setUpFakeYoutubePlayerPlatform() {
  final platform = FakeYoutubePlayerPlatform();
  YoutubePlayerPlatform.instance = platform;
  return platform;
}

class FakeYoutubePlayerPlatform extends YoutubePlayerPlatform {
  Future<YoutubePlayerHost> Function(YoutubeHostParams params)? onCreateHost;
  int createHostCount = 0;

  @override
  Future<YoutubePlayerHost> createHost(YoutubeHostParams params) async {
    createHostCount++;
    if (onCreateHost != null) {
      return onCreateHost!(params);
    }
    return FakeYoutubePlayerHost();
  }
}

class FakeYoutubePlayerHost implements YoutubePlayerHost {
  late final StreamController<PlayerEvent> _events;
  final _navigations = StreamController<NavigationRequest>.broadcast();
  final _fullscreen = StreamController<bool>.broadcast();
  bool _readyEmitted = false;
  bool _disposed = false;

  FakeYoutubePlayerHost({bool emitReady = true}) {
    _events = StreamController<PlayerEvent>.broadcast(
      onListen: () {
        if (!emitReady || _readyEmitted || _disposed) return;
        _readyEmitted = true;
        Future.microtask(() {
          if (_disposed) return;
          _events.add(const ReadyEvent());
          _events.add(const StateChangeEvent(PlayerState.cued));
        });
      },
    );
  }

  void emitEvent(PlayerEvent event) {
    if (!_disposed) {
      _events.add(event);
    }
  }

  void emitLoadError([String description = 'Network error']) {
    emitEvent(LoadErrorEvent(YoutubeLoadError(description: description)));
  }

  @override
  Stream<PlayerEvent> get events => _events.stream;

  @override
  Stream<NavigationRequest> get navigations => _navigations.stream;

  @override
  bool get supportsElementControl => false;

  @override
  void setHiddenElements(Set<PlayerElement> elements) {}

  @override
  void resolveClick(int clickId, {required bool allow}) {}

  @override
  Stream<bool> get fullscreenChanges => _fullscreen.stream;

  @override
  void call(PlayerMethod method, [List<Object?> args = const []]) {}

  @override
  Future<Object?> query(
    PlayerMethod method, [
    List<Object?> args = const [],
  ]) async => null;

  @override
  void setBackgroundColor(Color color) {}

  @override
  void exitFullscreen() {}

  @override
  Widget buildView({
    Set<Factory<OneSequenceGestureRecognizer>> gestureRecognizers = const {},
  }) {
    return const SizedBox.expand(key: ValueKey('fake-youtube-player'));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_events.close());
    unawaited(_navigations.close());
    unawaited(_fullscreen.close());
  }
}
