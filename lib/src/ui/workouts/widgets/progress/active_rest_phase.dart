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

enum ActiveRestPhase { resting, ready, overtime }

final class ActiveRestSnapshot {
  final int remainingSecs;
  final double progress;
  final int limitSecs;
  final ActiveRestPhase phase;

  const ActiveRestSnapshot({
    required this.remainingSecs,
    required this.progress,
    required this.limitSecs,
    required this.phase,
  });
}

ActiveRestSnapshot computeRestSnapshot({
  required int elapsedSecs,
  required int recommendedSecs,
  int? maxSecs,
}) {
  final safeRec = recommendedSecs > 0 ? recommendedSecs : 1;
  final hasRange = maxSecs != null && maxSecs > safeRec;
  final limitSecs = hasRange ? maxSecs : safeRec;
  final remaining = limitSecs - elapsedSecs;
  final progress = limitSecs <= 0
      ? 0.0
      : (remaining / limitSecs).clamp(0.0, 1.0).toDouble();

  final ActiveRestPhase phase;
  if (remaining < 0) {
    phase = ActiveRestPhase.overtime;
  } else if ((hasRange && elapsedSecs >= safeRec) || remaining == 0) {
    phase = ActiveRestPhase.ready;
  } else {
    phase = ActiveRestPhase.resting;
  }

  return ActiveRestSnapshot(
    remainingSecs: remaining,
    progress: progress,
    limitSecs: limitSecs,
    phase: phase,
  );
}

String formatSignedRestTime(int remainingSecs) {
  final sign = remainingSecs < 0 ? '-' : '';
  final abs = remainingSecs.abs();
  if (abs >= 3600) {
    final hours = abs ~/ 3600;
    final minutes = (abs % 3600) ~/ 60;
    final seconds = abs % 60;
    return '$sign${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  final minutes = abs ~/ 60;
  final seconds = abs % 60;
  return '$sign${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}
