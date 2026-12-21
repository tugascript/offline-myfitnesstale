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
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

class InMemoryFlutterSecureStorage extends FlutterSecureStorage {
  final Map<String, String> data = {};
  bool throwOnRead = false;
  bool throwOnWrite = false;
  bool throwOnDelete = false;

  InMemoryFlutterSecureStorage();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnWrite) {
      throw PlatformException(code: 'SECURE_STORAGE_WRITE_ERR');
    }
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnRead) {
      throw PlatformException(code: 'SECURE_STORAGE_READ_ERR');
    }
    return data[key];
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (throwOnDelete) {
      throw PlatformException(code: 'SECURE_STORAGE_DELETE_ERR');
    }
    data.remove(key);
  }
}

class FakeBackupSchedulerClient implements BackupSchedulerClient {
  int syncCalls = 0;
  int cancelCalls = 0;
  int lockAcquireCalls = 0;
  bool throwOnSync = false;
  bool throwOnCancel = false;
  bool lockAcquired = true;
  int? lastEarliestBeginSeconds;
  int? lastRecordedCompletedAt;

  @override
  Future<void> cancelSchedule() async {
    cancelCalls++;
    if (throwOnCancel) {
      throw PlatformException(code: 'SCHEDULER_CANCEL_ERR');
    }
  }

  @override
  Future<void> releaseExecutionLock() async {}

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int intervalHours,
    required int earliestBeginSeconds,
    required bool requiresNetwork,
    required bool requiresUnmetered,
    int? lastCompletedAt,
  }) async {
    syncCalls++;
    lastEarliestBeginSeconds = earliestBeginSeconds;
    if (throwOnSync) {
      throw PlatformException(code: 'SCHEDULER_ERR');
    }
  }

  @override
  Future<void> recordLastCompletedAt(int unixSeconds) async {
    lastRecordedCompletedAt = unixSeconds;
  }

  @override
  Future<bool> tryAcquireExecutionLock() async {
    lockAcquireCalls++;
    return lockAcquired;
  }
}

class FakeNetworkConnectivityClient implements NetworkConnectivityClient {
  List<ConnectivityResult> results;

  FakeNetworkConnectivityClient([
    this.results = const [ConnectivityResult.wifi],
  ]);

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => results;
}

class FakeBackupDestination implements BackupDestination {
  @override
  final BackupProvider provider;

  final Map<String, Uint8List> storedBytes = {};
  final List<RemoteBackupFileDto> files = [];
  final List<String> deletedIds = [];
  int disconnectCalls = 0;
  int disposeCalls = 0;
  int _counter = 0;

  BackupDestinationSetupResult connectResult =
      const BackupDestinationSetupResult(
        destinationUri: 'folder-1',
        destinationLabel: 'My Fitness Tale Backups',
      );
  Object? connectError;
  Object? uploadError;
  Object? downloadError;
  Object? listError;

  FakeBackupDestination(this.provider);

  @override
  Future<BackupDestinationSetupResult> connect() async {
    if (connectError != null) throw connectError!;
    return connectResult;
  }

  @override
  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
  }) async {
    for (final id in remoteFileIds) {
      deletedIds.add(id);
      storedBytes.remove(id);
      files.removeWhere((f) => f.id == id);
    }
  }

  @override
  Future<void> disconnect({String? destinationUri}) async {
    disconnectCalls++;
  }

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    if (downloadError != null) throw downloadError!;
    await destinationFile.writeAsBytes(storedBytes[file.id]!, flush: true);
  }

  @override
  Future<bool> isAvailable({String? destinationUri}) async => true;

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    if (listError != null) throw listError!;
    return List<RemoteBackupFileDto>.from(files);
  }

  @override
  Future<UploadedBackupFile> uploadBackup({
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
    String? destinationUri,
  }) async {
    if (uploadError != null) throw uploadError!;
    _counter++;
    final id = 'remote-$_counter';
    final bytes = await stagedFile.readAsBytes();
    storedBytes[id] = bytes;
    files.add(
      RemoteBackupFileDto(
        id: id,
        fileName: fileName,
        sizeBytes: bytes.length,
        modifiedAt: DateTime.utc(2026, 12, 16).add(Duration(minutes: _counter)),
        isEncrypted: encrypted,
      ),
    );
    return UploadedBackupFile(
      remoteFileId: id,
      fileName: fileName,
      sizeBytes: bytes.length,
      destinationUri: 'folder-1',
      destinationLabel: 'My Fitness Tale Backups',
    );
  }

  @override
  void dispose() {
    disposeCalls++;
  }
}
