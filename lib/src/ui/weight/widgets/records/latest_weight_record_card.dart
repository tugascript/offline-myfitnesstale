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
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/weight_record_cubit.dart';

class LatestWeightRecordCard extends StatelessWidget {
  final Units units;
  final bool isLoading;
  final bool isMutating;
  final WeightRecordDto? weightRecord;
  final VoidCallback onEdit;

  const LatestWeightRecordCard({
    super.key,
    required this.units,
    required this.isLoading,
    this.isMutating = false,
    required this.weightRecord,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final effectiveLoading = isLoading || weightRecord == null;

    return LatestRecordCard(
      title: 'Latest Weight Record',
      isLoading: effectiveLoading,
      isActionLoading: isMutating,
      editButtonKey: const ValueKey('latest-weight-record-edit'),
      onEdit: onEdit,
      deleteButtonKey: const ValueKey('latest-weight-record-delete'),
      onDelete: () {
        final cubit = context.read<WeightRecordCubit>();
        final recordId = weightRecord?.id;
        showAppConfirmationDialog(
          context: context,
          title: 'Delete Weight Record',
          icon: Icons.delete,
          confirmLabel: 'Delete',
          isDestructive: true,
          content: 'Are you sure you want to delete this weight record? This action cannot be undone.',
          onConfirm: () {
            if (recordId != null) {
              cubit.deleteWeightRecord(recordId);
            }
          },
        );
      },
      crossAxisAlignment: CrossAxisAlignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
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
                    Formatters.formatWeightGrams(
                      units,
                      weightRecord?.weight ?? 0,
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (weightRecord != null &&
                  weightRecord?.fatPercentage != null) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.water_drop_outlined,
                      size: sizes.subtitleIconSize,
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    Text(
                      Formatters.formatBodyFatPercent(
                        weightRecord!.fatPercentage!,
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: sizes.subtitleFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          SizedBox(height: sizes.spacing),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calendar_today, size: sizes.subtitleIconSize),
              SizedBox(width: sizes.quarterSpacing),
              Flexible(
                child: Text(
                  Formatters.formatRelativeDate(
                    units,
                    weightRecord?.recordDate ?? DateTime.now(),
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
