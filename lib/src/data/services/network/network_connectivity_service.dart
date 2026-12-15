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

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

abstract interface class NetworkConnectivityClient {
  Future<List<ConnectivityResult>> checkConnectivity();
}

final class _PluginNetworkConnectivityClient
    implements NetworkConnectivityClient {
  final Connectivity _connectivity;

  _PluginNetworkConnectivityClient([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() {
    return _connectivity.checkConnectivity();
  }
}

final class _AlwaysWifiConnectivityClient implements NetworkConnectivityClient {
  const _AlwaysWifiConnectivityClient();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async {
    return const [ConnectivityResult.wifi];
  }
}

final class NetworkConnectivityService {
  static final Logger _logger = Logger('NetworkConnectivityService');

  final NetworkConnectivityClient _client;

  NetworkConnectivityService({NetworkConnectivityClient? client})
    : _client = client ?? _defaultClient();

  factory NetworkConnectivityService.create({
    NetworkConnectivityClient? client,
  }) => NetworkConnectivityService(client: client);

  static NetworkConnectivityClient _defaultClient() {
    if (Platform.isAndroid || Platform.isIOS) {
      return _PluginNetworkConnectivityClient();
    }
    return const _AlwaysWifiConnectivityClient();
  }

  Future<bool> isConnected() async {
    try {
      final results = await _client.checkConnectivity();
      return results.any((result) => result != ConnectivityResult.none);
    } on MissingPluginException {
      return true;
    } catch (e, st) {
      _logger.warning('Failed to check network connectivity', e, st);
      return false;
    }
  }

  Future<bool> isOnWifi() async {
    try {
      final results = await _client.checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } on MissingPluginException {
      return true;
    } catch (e, st) {
      _logger.warning('Failed to check Wi-Fi connectivity', e, st);
      return false;
    }
  }
}
