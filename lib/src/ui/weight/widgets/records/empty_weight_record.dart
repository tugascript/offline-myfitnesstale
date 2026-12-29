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

import '../../../core/design_system/design_system.dart';
import './editor/create_weight_record_modal.dart';

class EmptyWeightRecord extends StatelessWidget {
  const EmptyWeightRecord({super.key});

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      illustration: const AppIllustration.emptyState(
        assetPath: 'assets/svgs/empty_states/empty_weight_record.svg',
      ),
      title: 'No weight records',
      actions: [
        AppTextButton(
          isLoading: false,
          isDense: true,
          label: 'Add your first weight record',
          icon: Icons.add,
          onPressed: () {
            showAppModal(
              context: context,
              builder: (_) => const CreateWeightRecordModal(),
            );
          },
        ),
      ],
    );
  }
}
