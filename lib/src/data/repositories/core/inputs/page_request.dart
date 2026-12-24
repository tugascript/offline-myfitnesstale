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

import '../../../services/common.dart';
import 'input.dart';

final class PageRequest extends Equatable implements Input {
  final int limit;
  final int offset;

  const PageRequest({this.limit = kDefaultLimit, this.offset = kDefaultOffset})
    : assert(limit > 0, 'limit must be positive.'),
      assert(offset >= 0, 'offset must be non-negative.');

  PageRequest copyWith({int? limit, int? offset}) =>
      PageRequest(limit: limit ?? this.limit, offset: offset ?? this.offset);

  @override
  List<Object?> get props => [limit, offset];
}
