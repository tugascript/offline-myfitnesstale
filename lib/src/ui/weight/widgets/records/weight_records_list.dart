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
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/weight_record_cubit.dart';
import './editor/edit_weight_record_modal.dart';

class WeightRecordsList extends StatelessWidget {
  final Units units;
  final List<WeightRecordDto> records;
  final bool isLoading;
  final bool isMutating;

  const WeightRecordsList({
    super.key,
    required this.units,
    required this.records,
    required this.isLoading,
    this.isMutating = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    if (isLoading && records.isEmpty) {
      return AppSkeleton(
        enabled: true,
        child: Column(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(height: sizes.halfSpacing),
              _WeightRecordCard(record: WeightRecordDto.empty(), units: units),
            ],
          ],
        ),
      );
    }

    return AppSkeleton(
      enabled: isLoading,
      child: Column(
        children: [
          for (var i = 0; i < records.length; i++) ...[
            if (i > 0) SizedBox(height: sizes.halfSpacing),
            _WeightRecordCard(
              record: records[i],
              units: units,
              isMutating: isMutating,
            ),
          ],
        ],
      ),
    );
  }
}

class _WeightRecordCard extends StatelessWidget {
  final Units units;
  final WeightRecordDto record;
  final bool isMutating;

  const _WeightRecordCard({
    required this.record,
    required this.units,
    this.isMutating = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: sizes.spacing,
              runSpacing: sizes.quarterSpacing,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.monitor_weight, size: sizes.iconSm),
                    SizedBox(width: sizes.quarterSpacing),
                    Text(
                      Formatters.formatWeightGrams(units, record.weight),
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (record.fatPercentage != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.water_drop_outlined, size: sizes.iconSm),
                      SizedBox(width: sizes.quarterSpacing),
                      Text(
                        Formatters.formatBodyFatPercent(record.fatPercentage!),
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today, size: sizes.iconSm),
                    SizedBox(width: sizes.quarterSpacing),
                    Text(
                      Formatters.formatRelativeDate(units, record.recordDate),
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppEditIconButton(
            isLoading: isMutating,
            onEdit: () {
              showAppModal(
                context: context,
                builder: (_) =>
                    EditWeightRecordModal(units: units, record: record),
              );
            },
          ),
          SizedBox(width: sizes.quarterSpacing),
          AppDeleteIconButton(
            isLoading: isMutating,
            onDelete: () {
              final cubit = context.read<WeightRecordCubit>();
              showAppConfirmationDialog(
                context: context,
                title: 'Delete Weight Record',
                icon: Icons.delete,
                content: 'Are you sure you want to delete this weight record? This action cannot be undone.',
                confirmLabel: 'Delete',
                isDestructive: true,
                onConfirm: () {
                  cubit.deleteWeightRecord(record.id);
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
