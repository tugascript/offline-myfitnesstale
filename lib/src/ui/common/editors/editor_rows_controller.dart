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

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Per-row notifier allowing single-row edits without rebuilding the whole list.
final class EditorRowNotifier<T> extends ChangeNotifier {
  EditorRowNotifier(this._value);

  T _value;

  T get value => _value;

  void update(T next) {
    _value = next;
    notifyListeners();
  }

  void markChanged() {
    notifyListeners();
  }
}

/// Mixin providing [mutateRows] so structural row edits rebuild before bumping
/// [EditorRowsController.dataVersion].
mixin EditorRowsHost<W extends StatefulWidget, T> on State<W> {
  EditorRowsController<T> get rows;

  /// Rebuilds with the new row structure first, then notifies data listeners.
  void mutateRows(VoidCallback change) {
    setState(change);
    rows.bumpVersion();
  }
}

/// Manages per-row [EditorRowNotifier] instances, version tracking, scroll
/// revelation, and incremental invalidity state for workout editors.
final class EditorRowsController<T> {
  EditorRowsController({required this.isInvalid, required this.idOf});

  final bool Function(T item) isInvalid;
  final Object Function(T item) idOf;

  final ScrollController scrollController = ScrollController();
  final GlobalKey _invalidKey = GlobalKey();
  late List<EditorRowNotifier<T>> _rows = [];
  final Set<EditorRowNotifier<T>> _ownedNotifiers = {};
  final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
  final Set<Object> _invalidIds = {};
  Object? _firstInvalidId;

  List<EditorRowNotifier<T>> get rows => _rows;
  List<T> get values => [for (final row in _rows) row.value];
  bool get isEmpty => _rows.isEmpty;
  bool get isNotEmpty => _rows.isNotEmpty;
  int get length => _rows.length;
  T? get lastOrNull => _rows.lastOrNull?.value;

  Key? keyIfFirstInvalid(T item) => isFirstInvalid(item) ? _invalidKey : null;

  /// Scrolls the first invalid row into view before running validation.
  Future<void> revealFirstInvalid() async {
    var invalidContext = _invalidKey.currentContext;
    final invalidIndex = firstInvalidIndex;
    if (invalidContext == null &&
        scrollController.hasClients &&
        invalidIndex != null &&
        _rows.isNotEmpty) {
      for (int attempt = 0; attempt < 3 && invalidContext == null; attempt++) {
        if (!scrollController.hasClients) return;
        final maxExtent = scrollController.position.maxScrollExtent;
        final fraction = _rows.length <= 1
            ? 0.0
            : invalidIndex / (_rows.length - 1);
        final targetOffset = (maxExtent * fraction).clamp(0.0, maxExtent);
        if ((targetOffset - scrollController.offset).abs() < 1.0) {
          break;
        }
        await scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
        invalidContext = _invalidKey.currentContext;
      }
    }
    if (invalidContext != null && invalidContext.mounted) {
      await Scrollable.ensureVisible(
        invalidContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: 0.25,
      );
    }
  }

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

  /// Removes a notifier created via [createRow] from ownership tracking and
  /// disposes it immediately so it cannot be disposed a second time later.
  void discardRow(EditorRowNotifier<T> row) {
    _ownedNotifiers.remove(row);
    row.dispose();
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

  void replaceAll(List<T> items) {
    final previous = List<EditorRowNotifier<T>>.of(_ownedNotifiers);
    _ownedNotifiers.clear();
    _rows = items.map(createRow).toList();
    _recomputeInvalid();
    if (previous.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final notifier in previous) {
          notifier.dispose();
        }
      });
    }
  }

  void replaceRows(List<EditorRowNotifier<T>> next) {
    final nextSet = next.toSet();
    final removed = <EditorRowNotifier<T>>[
      for (final notifier in _ownedNotifiers)
        if (!nextSet.contains(notifier)) notifier,
    ];
    for (final notifier in removed) {
      _ownedNotifiers.remove(notifier);
    }
    _rows = List<EditorRowNotifier<T>>.of(next);
    _recomputeInvalid();
    if (removed.isNotEmpty) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final notifier in removed) {
          notifier.dispose();
        }
      });
    }
  }

  void add(T data) {
    _rows.add(createRow(data));
    _updateRowInvalidity(data);
  }

  void insertData(int index, T data) {
    _rows.insert(index.clamp(0, _rows.length), createRow(data));
    _recomputeInvalid();
  }

  void insertAllData(int index, Iterable<T> items) {
    final created = [for (final item in items) createRow(item)];
    if (created.isEmpty) return;
    _rows.insertAll(index.clamp(0, _rows.length), created);
    _recomputeInvalid();
  }

  /// Merges [entries] back into `_rows` in a single linear pass while
  /// preserving surviving [EditorRowNotifier] instances and recomputing
  /// invalidity exactly once.
  void restoreEntries(Iterable<({int index, T data})> entries) {
    final sorted = entries.toList()..sort((a, b) => a.index.compareTo(b.index));
    if (sorted.isEmpty) return;
    final merged = <EditorRowNotifier<T>>[];
    var existingCursor = 0;
    for (final entry in sorted) {
      final targetIndex = entry.index.clamp(
        0,
        merged.length + (_rows.length - existingCursor),
      );
      while (merged.length < targetIndex && existingCursor < _rows.length) {
        merged.add(_rows[existingCursor++]);
      }
      merged.add(createRow(entry.data));
    }
    while (existingCursor < _rows.length) {
      merged.add(_rows[existingCursor++]);
    }
    _rows = merged;
    _recomputeInvalid();
  }

  void insertRow(int index, EditorRowNotifier<T> row) {
    _ownedNotifiers.add(row);
    _rows.insert(index.clamp(0, _rows.length), row);
    _recomputeInvalid();
  }

  void updateRow(EditorRowNotifier<T> row, T next, {bool bumpVersion = true}) {
    final previousId = idOf(row.value);
    final nextId = idOf(next);
    if (previousId != nextId) {
      _invalidIds.remove(previousId);
    }
    _updateRowInvalidity(next, notifyFirstInvalidChange: true);
    row.update(next);
    if (bumpVersion) dataVersion.value++;
  }

  void bumpVersion() {
    dataVersion.value++;
  }

  void dispose() {
    scrollController.dispose();
    for (final notifier in _ownedNotifiers) {
      notifier.dispose();
    }
    dataVersion.dispose();
  }
}
