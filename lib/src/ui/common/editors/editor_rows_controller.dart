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

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'editor_row_notifier.dart';

/// Manages per-row [EditorRowNotifier] instances, version tracking, and
/// incremental invalidity state for workout editors.
final class EditorRowsController<T> {
  EditorRowsController({required this.isInvalid, required this.idOf});

  final bool Function(T item) isInvalid;
  final Object Function(T item) idOf;

  late List<EditorRowNotifier<T>> _rows = [];
  final List<EditorRowNotifier<T>> _ownedNotifiers = [];
  final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
  final Set<Object> _invalidIds = {};
  Object? _firstInvalidId;

  List<EditorRowNotifier<T>> get rows => _rows;
  List<T> get values => [for (final row in _rows) row.value];
  bool get isEmpty => _rows.isEmpty;
  bool get isNotEmpty => _rows.isNotEmpty;
  int get length => _rows.length;
  T? get lastOrNull => _rows.lastOrNull?.value;

  int? get firstInvalidIndex {
    if (_invalidIds.isEmpty) return null;
    final idx = _rows.indexWhere(
      (row) => _invalidIds.contains(idOf(row.value)),
    );
    return idx == -1 ? null : idx;
  }

  bool isRowInvalid(T item) => _invalidIds.contains(idOf(item));
  bool isFirstInvalid(T item) => idOf(item) == _firstInvalidId;

  EditorRowNotifier<T> createRow(T data) {
    final notifier = EditorRowNotifier<T>(data);
    _ownedNotifiers.add(notifier);
    return notifier;
  }

  Object? _computeFirstInvalidId() => _rows
      .map((row) => idOf(row.value))
      .where(_invalidIds.contains)
      .firstOrNull;

  void _recomputeInvalid() {
    _invalidIds.clear();
    _firstInvalidId = null;
    for (final row in _rows) {
      final item = row.value;
      if (isInvalid(item)) {
        final id = idOf(item);
        _invalidIds.add(id);
        _firstInvalidId ??= id;
      }
    }
  }

  void _updateRowInvalidity(T item, {bool notifyFirstInvalidChange = false}) {
    final id = idOf(item);
    final rowInvalid = isInvalid(item);
    final wasInvalid = _invalidIds.contains(id);
    if (rowInvalid == wasInvalid) return;
    final previousFirstInvalidId = _firstInvalidId;
    if (rowInvalid) {
      _invalidIds.add(id);
      _firstInvalidId = _firstInvalidId == null ? id : _computeFirstInvalidId();
    } else {
      _invalidIds.remove(id);
      if (_firstInvalidId == id) {
        _firstInvalidId = _computeFirstInvalidId();
      }
    }
    if (notifyFirstInvalidChange && _firstInvalidId != previousFirstInvalidId) {
      for (final row in _rows) {
        final rowId = idOf(row.value);
        if (rowId == id) continue;
        if (rowId == previousFirstInvalidId || rowId == _firstInvalidId) {
          row.markChanged();
        }
      }
    }
  }

  void replaceAll(List<T> items, {bool bumpVersion = true}) {
    final previous = List<EditorRowNotifier<T>>.of(_ownedNotifiers);
    _ownedNotifiers.clear();
    _rows = items.map(createRow).toList();
    _recomputeInvalid();
    if (bumpVersion) dataVersion.value++;
    if (previous.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final notifier in previous) {
          notifier.dispose();
        }
      });
    }
  }

  void replaceRows(List<EditorRowNotifier<T>> next, {bool bumpVersion = true}) {
    _rows = List<EditorRowNotifier<T>>.of(next);
    _recomputeInvalid();
    if (bumpVersion) dataVersion.value++;
  }

  void add(T data, {bool bumpVersion = true}) {
    _rows.add(createRow(data));
    _updateRowInvalidity(data);
    if (bumpVersion) dataVersion.value++;
  }

  void insertRow(
    int index,
    EditorRowNotifier<T> row, {
    bool bumpVersion = true,
  }) {
    _rows.insert(index.clamp(0, _rows.length), row);
    _recomputeInvalid();
    if (bumpVersion) dataVersion.value++;
  }

  void updateRow(EditorRowNotifier<T> row, T next, {bool bumpVersion = true}) {
    row.update(next);
    _updateRowInvalidity(next, notifyFirstInvalidChange: true);
    if (bumpVersion) dataVersion.value++;
  }

  void markRowChanged(EditorRowNotifier<T> row) {
    row.markChanged();
    _updateRowInvalidity(row.value, notifyFirstInvalidChange: true);
    dataVersion.value++;
  }

  void bumpVersion() {
    dataVersion.value++;
  }

  void dispose() {
    for (final notifier in _ownedNotifiers) {
      notifier.dispose();
    }
    dataVersion.dispose();
  }
}
