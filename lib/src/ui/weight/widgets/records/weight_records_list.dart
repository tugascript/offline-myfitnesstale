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
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/weight_record_cubit.dart';
import './editor/edit_weight_record_modal.dart';

class WeightRecordsList extends StatelessWidget {
  final Units units;
  final List<WeightRecordDto> records;
  final bool isLoading;

  const WeightRecordsList({
    super.key,
    required this.units,
    required this.records,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppSkeleton(
      enabled: isLoading && records.isNotEmpty,
      child: AppPaginatedList<WeightRecordDto>(
        items: records,
        isLoading: isLoading,
        padding: EdgeInsets.zero,
        separatorSpacing: sizes.halfSpacing,
        loadingPlaceholder: AppSkeleton(
          enabled: true,
          child: ListView.separated(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 2,
            separatorBuilder: (_, _) => SizedBox(height: sizes.halfSpacing),
            itemBuilder: (_, _) => _WeightRecordCard(
              record: WeightRecordDto.empty(),
              units: units,
            ),
          ),
        ),
        itemBuilder: (context, record, index) =>
            _WeightRecordCard(record: record, units: units),
      ),
    );
  }
}

class _WeightRecordCard extends StatelessWidget {
  final Units units;
  final WeightRecordDto record;

  const _WeightRecordCard({required this.record, required this.units});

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
                      '${_displayWeight()} ${units == Units.imperial ? 'LBS' : 'KG'}',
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
                        _displayBodyFatPercentage(),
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
            onEdit: () {
              showAppModal(
                context: context,
                builder: (_) =>
                    EditWeightRecordModal(units: units, record: record),
              );
            },
          ),
          AppDeleteIconButton(
            onDelete: () {
              final cubit = context.read<WeightRecordCubit>();
              showAppConfirmationDialog(
                context: context,
                title: 'Delete Weight Record',
                icon: Icons.delete,
                content: 'Are you sure you want to delete this weight record?',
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

  String _displayWeight() {
    if (units == Units.imperial) {
      return Converters.gramsToLbs(record.weight).toStringAsFixed(2);
    }

    return Converters.gramsToKg(record.weight).toStringAsFixed(2);
  }

  String _displayBodyFatPercentage() {
    if (record.fatPercentage == null) {
      return '';
    }

    return '${Converters.intPercentToDouble(record.fatPercentage!).toStringAsFixed(2)}%';
  }
}
