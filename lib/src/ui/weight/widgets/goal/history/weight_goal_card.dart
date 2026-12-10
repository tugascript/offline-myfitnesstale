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

import '../../../../../data/repositories/weight/dtos/weight_goal_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../view_models/weight_record_cubit.dart';
import '../goal_date.dart';
import '../goal_status_badge.dart';

class WeightGoalCard extends StatelessWidget {
  final Units units;
  final WeightGoalDto weightGoal;

  const WeightGoalCard({
    super.key,
    required this.units,
    required this.weightGoal,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _displayWeight(),
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(width: sizes.spacing),
              Expanded(
                child: GoalPhaseBadge(
                  phase: weightGoal.phase,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: sizes.spacing,
            runSpacing: sizes.halfSpacing,
            children: [
              GoalDate(
                icon: Icons.flag_outlined,
                units: units,
                date: weightGoal.startDate,
              ),
              if (weightGoal.completedAt != null)
                GoalDate(
                  icon: Icons.emoji_events_outlined,
                  units: units,
                  date: weightGoal.completedAt,
                ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              Expanded(
                child: GoalStatusBadge(
                  status: weightGoal.status,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: sizes.spacing),
              AppDeleteIconButton(
                onDelete: () {
                  final cubit = context.read<WeightRecordCubit>();
                  showAppConfirmationDialog(
                    context: context,
                    title: 'Delete Weight Goal',
                    icon: Icons.delete,
                    isDestructive: true,
                    content: 'Are you sure you want to delete this weight goal? This action cannot be undone.',
                    onConfirm: () {
                      cubit.deleteWeightGoal(weightGoal.id);
                    },
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _displayWeight() {
    switch (units) {
      case Units.metric:
        return '${Converters.gramsToKg(weightGoal.targetWeight).toStringAsFixed(2)}KG';
      case Units.imperial:
        return '${Converters.gramsToLbs(weightGoal.targetWeight).toStringAsFixed(2)}LBS';
    }
  }
}
