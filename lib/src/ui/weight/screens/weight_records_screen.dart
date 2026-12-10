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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../widgets/records/editor/create_weight_record_modal.dart';
import '../widgets/records/latest_weight_record.dart';
import '../widgets/records/weight_records_history.dart';

class WeightRecordsScreen extends StatelessWidget {
  static const name = 'weight-records';

  const WeightRecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Weight Logs',
      scrollable: true,
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, state) {
            final units = state.system?.units ?? Units.metric;
            return Column(
              children: [
                LatestWeightRecord(units: units),
                SizedBox(height: sizes.doubleSpacing),
                WeightRecordsHistory(units: units),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('weight-record-add'),
        tooltip: 'Log weight',
        onPressed: () {
          showAppModal(
            context: context,
            builder: (_) => const CreateWeightRecordModal(),
          );
        },
      ),
    );
  }
}
