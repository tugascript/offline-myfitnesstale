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

import '../../../../../data/repositories/weight/inputs/weight_record_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../utils/nullable.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import './weight_record_form.dart';

class CreateWeightRecordModal extends StatefulWidget {
  const CreateWeightRecordModal({super.key});

  @override
  State<CreateWeightRecordModal> createState() =>
      _CreateWeightRecordModalState();
}

class _CreateWeightRecordModalState extends State<CreateWeightRecordModal> {
  late final DateTime _initialDate = DateTime.now();
  bool _isDirty = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final units = context.select(
      (ProfileCubit c) => c.state.system?.units ?? Units.metric,
    );

    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      builder: (context, weightRecordState) {
        final isMutating = weightRecordState.isMutating;

        return AppGuardedModal(
          title: 'Log Weight',
          icon: Icons.monitor_weight_outlined,
          isBusy: isMutating,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          child: WeightRecordForm(
            isLoading: isMutating,
            submitLabel: 'LOG WEIGHT',
            initialDate: _initialDate,
            initialWeight: weightRecordState.latestWeightRecord?.weight,
            units: units,
            onDirtyChanged: (dirty) {
              if (_isDirty != dirty) {
                setState(() => _isDirty = dirty);
              }
            },
            onSubmit:
                ({
                  int? bodyFat,
                  required DateTime date,
                  required int weight,
                }) async {
                  if (_errorMessage != null) {
                    setState(() => _errorMessage = null);
                  }
                  final cubit = context.read<WeightRecordCubit>();
                  final ok = await cubit.createWeightRecord(
                    WeightRecordInput(
                      weight: weight,
                      recordDate: date,
                      fatPercentage: Nullable(bodyFat),
                    ),
                  );
                  if (!context.mounted) return;
                  if (ok) {
                    Navigator.of(context).pop();
                  } else {
                    setState(() {
                      _errorMessage =
                          cubit.state.error?.description ??
                          'Failed to create weight record';
                    });
                  }
                },
          ),
        );
      },
    );
  }
}
