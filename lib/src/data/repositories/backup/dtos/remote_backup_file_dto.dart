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

import 'package:equatable/equatable.dart';

final class RemoteBackupFileDto extends Equatable {
  final String id;
  final String fileName;
  final int sizeBytes;
  final DateTime modifiedAt;
  final bool isEncrypted;
  final bool isDownloaded;

  const RemoteBackupFileDto({
    required this.id,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isEncrypted,
    this.isDownloaded = true,
  });

  @override
  List<Object?> get props => [
    id,
    fileName,
    sizeBytes,
    modifiedAt,
    isEncrypted,
    isDownloaded,
  ];
}
