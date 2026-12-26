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

import 'dto.dart';

final class PaginatedDto<T> extends Equatable implements Dto {
  final List<T> data;
  final int total;
  final int limit;
  final int offset;

  const PaginatedDto({
    required this.data,
    required this.total,
    required this.limit,
    required this.offset,
  });

  static PaginatedDto<T> mapData<T, U>({
    required List<U> data,
    required T Function(U) mapper,
    required int total,
    required int limit,
    required int offset,
  }) {
    return PaginatedDto<T>(
      data: data.map(mapper).toList(),
      total: total,
      limit: limit,
      offset: offset,
    );
  }

  @override
  PaginatedDto<T> copyWith({
    List<T>? data,
    int? total,
    int? limit,
    int? offset,
  }) {
    return PaginatedDto<T>(
      data: data ?? this.data,
      total: total ?? this.total,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  @override
  List<Object?> get props => [data, total, limit, offset];
}
