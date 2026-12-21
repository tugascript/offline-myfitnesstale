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
import '../../../../../data/repositories/weight/inputs/weight_record_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../utils/nullable.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import './weight_record_form.dart';

class EditWeightRecordModal extends StatefulWidget {
  final Units units;
  final WeightRecordDto record;

  const EditWeightRecordModal({
    super.key,
    required this.units,
    required this.record,
  });

  @override
  State<EditWeightRecordModal> createState() => _EditWeightRecordModalState();
}

class _EditWeightRecordModalState extends State<EditWeightRecordModal> {
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      builder: (context, state) {
        final isMutating = state.isMutating;

        return PopScope(
          canPop: !isMutating,
          child: AppModal(
            title: 'Edit Weight Record',
            icon: Icons.monitor_weight_outlined,
            canClose: !isMutating,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage case final errorMessage?) ...[
                  AppCallout(
                    tone: AppCalloutTone.danger,
                    icon: Icons.error_outline,
                    message: errorMessage,
                  ),
                  SizedBox(height: sizes.spacing),
                ],
                WeightRecordForm(
                  isLoading: isMutating,
                  submitLabel: 'UPDATE WEIGHT RECORD',
                  submitIcon: Icons.save,
                  initialDate: widget.record.recordDate,
                  initialWeight: widget.record.weight,
                  initialBodyFatPercentage: widget.record.fatPercentage,
                  units: widget.units,
                  onSubmit:
                      ({
                        int? bodyFat,
                        required DateTime date,
                        required int weight,
                      }) async {
                        if (_errorMessage != null) {
                          setState(() {
                            _errorMessage = null;
                          });
                        }
                        final cubit = context.read<WeightRecordCubit>();
                        final ok = await cubit.updateWeightRecord(
                          widget.record.id,
                          WeightRecordInput(
                            weight: weight,
                            recordDate: date,
                            fatPercentage: Nullable(bodyFat),
                            pictureUri: Nullable(widget.record.pictureUri),
                          ),
                        );
                        if (!context.mounted) return;
                        if (ok) {
                          Navigator.of(context).pop();
                        } else {
                          setState(() {
                            _errorMessage =
                                cubit.state.error?.description ??
                                'Failed to update weight record';
                          });
                        }
                      },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
