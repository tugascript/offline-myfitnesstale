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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/backup/backup_repository.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import 'states/backup_state.dart';

class BackupCubit extends Cubit<BackupState> {
  final BackupRepository _backupRepository;
  final Logger _logger = Logger('Backup Cubit');

  BackupCubit({required this._backupRepository}) : super(BackupState.initial());

  Future<void> exportDataToJson() async {
    if (state.isExporting) {
      _logger.info('JSON export already in progress, skipping');
      return;
    }

    _logger.info('Exporting database data to JSON');
    emit(state.copyWith(isExporting: true, error: const Nullable(null)));

    final result = await _backupRepository.exportDataToJson();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to export data to JSON', error);
      emit(
        state.copyWith(
          isExporting: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    _logger.info('Exported data to JSON: ${result.value.fileName}');
    emit(
      state.copyWith(
        isExporting: false,
        lastExport: Nullable(result.value),
        error: const Nullable(null),
      ),
    );
  }
}
