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

import '../../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';
import '../../../view_models/weight_record_cubit.dart';
import './edit_weight_record_modal.dart';

class WeightRecordPointDetailsModal extends StatelessWidget {
  final BuildContext parentContext;
  final Units units;
  final WeightRecordDto record;

  const WeightRecordPointDetailsModal({
    super.key,
    required this.parentContext,
    required this.units,
    required this.record,
  });

  static Future<void> show({
    required BuildContext context,
    required Units units,
    required WeightRecordDto record,
  }) {
    final parentContext = context;
    return showAppModal(
      context: context,
      builder: (_) => WeightRecordPointDetailsModal(
        parentContext: parentContext,
        units: units,
        record: record,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final weightValue = units == Units.metric
        ? Converters.gramsToKg(record.weight).toStringAsFixed(2)
        : Converters.gramsToLbs(record.weight).toStringAsFixed(1);
    final weightUnit = units == Units.metric ? 'KG' : 'LBS';

    return ChartPointDetailsModal(
      title: 'Weight Log',
      icon: Icons.monitor_weight_outlined,
      details: [
        Wrap(
          spacing: sizes.doubleSpacing,
          runSpacing: sizes.halfSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.monitor_weight, size: sizes.subtitleIconSize),
                SizedBox(width: sizes.quarterSpacing),
                Text(
                  '$weightValue $weightUnit',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (record.fatPercentage != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.water_drop_outlined, size: sizes.subtitleIconSize),
                  SizedBox(width: sizes.quarterSpacing),
                  Text(
                    '${Converters.intPercentToDouble(record.fatPercentage!).toStringAsFixed(2)} %',
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
          ],
        ),
        Row(
          children: [
            Icon(Icons.calendar_today, size: sizes.subtitleIconSize),
            SizedBox(width: sizes.quarterSpacing),
            Flexible(
              child: Text(
                Formatters.formatRelativeDate(units, record.recordDate),
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  color: colors.textSubtle,
                ),
              ),
            ),
          ],
        ),
      ],
      onEdit: () {
        Navigator.of(context).pop();
        showAppModal(
          context: parentContext,
          builder: (_) => EditWeightRecordModal(units: units, record: record),
        );
      },
      onDelete: () {
        final cubit = parentContext.read<WeightRecordCubit>();
        Navigator.of(context).pop();
        showAppConfirmationDialog(
          context: parentContext,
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
    );
  }
}
