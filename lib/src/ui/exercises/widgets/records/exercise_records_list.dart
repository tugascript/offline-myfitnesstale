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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import './exercise_record_card.dart';

class ExerciseRecordsList extends StatelessWidget {
  final Units units;
  final ExerciseDto exercise;
  final bool isLoading;
  final bool isMutating;
  final List<ExerciseRecordDto> records;

  const ExerciseRecordsList({
    super.key,
    required this.units,
    required this.exercise,
    required this.isLoading,
    this.isMutating = false,
    required this.records,
  });

  @override
  Widget build(BuildContext context) {
    return AppPaginatedList<ExerciseRecordDto>(
      items: records,
      isLoading: isLoading,
      padding: EdgeInsets.zero,
      separatorSpacing: 0,
      loadingPlaceholder: AppSkeleton(
        enabled: true,
        child: ListView.builder(
          itemCount: 3,
          itemBuilder: (_, _) => ExerciseRecordCard(
            units: units,
            exercise: exercise,
            record: ExerciseRecordDto.empty(),
          ),
        ),
      ),
      itemBuilder: (context, record, _) => ExerciseRecordCard(
        units: units,
        exercise: exercise,
        record: record,
        isLoading: isMutating,
      ),
    );
  }
}
