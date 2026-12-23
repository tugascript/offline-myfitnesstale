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

import '../../../data/services/diagnostics/local_crash_log_service.dart';
import 'states/crash_logs_state.dart';

class CrashLogsCubit extends Cubit<CrashLogsState> {
  final LocalCrashLogService _service;
  final Logger _logger = Logger('CrashLogsCubit');

  CrashLogsCubit({LocalCrashLogService? crashLogService})
    : _service = crashLogService ?? LocalCrashLogService.create(),
      super(CrashLogsState.initial());

  Future<CrashLogExportResult?> exportCrashLogs() async {
    if (state.isWorking) return null;
    emit(state.copyWith(isWorking: true));
    try {
      return await _service.exportCrashLogs();
    } catch (e, st) {
      _logger.warning('Failed to export crash logs', e, st);
      return null;
    } finally {
      if (!isClosed) emit(state.copyWith(isWorking: false));
    }
  }

  Future<bool> clearCrashLogs() async {
    if (state.isWorking) return false;
    emit(state.copyWith(isWorking: true));
    try {
      return await _service.clearCrashLogs();
    } catch (e, st) {
      _logger.warning('Failed to clear crash logs', e, st);
      return false;
    } finally {
      if (!isClosed) emit(state.copyWith(isWorking: false));
    }
  }
}
