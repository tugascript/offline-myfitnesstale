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

sealed class Result<T, E> {
  const Result();

  bool isOk();

  bool isErr();

  T get value;

  E get error;
}

final class Ok<T, E> extends Result<T, E> {
  @override
  final T value;

  const Ok(this.value);

  @override
  bool isOk() => true;

  @override
  bool isErr() => false;

  @override
  E get error => throw StateError('Cannot get error from Ok');
}

final class Err<T, E> extends Result<T, E> {
  @override
  final E error;

  const Err(this.error);

  @override
  bool isOk() => false;

  @override
  bool isErr() => true;

  @override
  T get value => throw StateError('Cannot get value from Err');
}

Result<T, E> ok<T, E>(T value) => Ok<T, E>(value);

Result<T, E> err<T, E>(E error) => Err<T, E>(error);
