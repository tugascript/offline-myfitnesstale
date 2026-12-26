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

enum _WhereUnion {
  and('AND'),
  or('OR');

  final String value;

  const _WhereUnion(this.value);
}

final class _WhereStatement {
  final String condition;
  final _WhereUnion union;

  const _WhereStatement(this.condition, this.union);
}

final class WhereBuilder {
  static const Object _unset = Object();

  final List<_WhereStatement> _where = [];
  final List<Object?> _args = [];

  String? get where {
    if (_where.isEmpty) {
      return null;
    }

    final String firstCondition = "(${_where.first.condition})";
    if (_where.length == 1) {
      return firstCondition;
    }

    return [
      firstCondition,
      ..._where.skip(1).map((e) => '${e.union.value} (${e.condition})'),
    ].join(' ');
  }

  List<Object?>? get args => _args.isEmpty ? null : List.unmodifiable(_args);

  void and(String condition, [Object? arg = _unset]) {
    _where.add(_WhereStatement(condition, _WhereUnion.and));

    if (!identical(arg, _unset)) {
      _args.add(arg);
    }
  }

  void or(String condition, [Object? arg = _unset]) {
    _where.add(_WhereStatement(condition, _WhereUnion.or));

    if (!identical(arg, _unset)) {
      _args.add(arg);
    }
  }

  void andArgs(String condition, Iterable<Object?> args) {
    _where.add(_WhereStatement(condition, _WhereUnion.and));
    _args.addAll(args);
  }

  void orArgs(String condition, Iterable<Object?> args) {
    _where.add(_WhereStatement(condition, _WhereUnion.or));
    _args.addAll(args);
  }

  void andGroup(WhereBuilder group) {
    final clause = group.where;
    if (clause == null) return;
    _where.add(_WhereStatement(clause, _WhereUnion.and));
    if (group._args.isNotEmpty) {
      _args.addAll(group._args);
    }
  }

  void orGroup(WhereBuilder group) {
    final clause = group.where;
    if (clause == null) return;
    _where.add(_WhereStatement(clause, _WhereUnion.or));
    if (group._args.isNotEmpty) {
      _args.addAll(group._args);
    }
  }
}
