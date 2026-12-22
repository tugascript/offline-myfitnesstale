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
import '../view_models/exercise_cubit.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/equipments/create_equipment_modal.dart';
import '../widgets/equipments/equipments_grid.dart';
import '../widgets/equipments/equipments_search_form.dart';

class EquipmentsListScreen extends StatefulWidget {
  static const name = 'equipments';

  const EquipmentsListScreen({super.key});

  @override
  State<EquipmentsListScreen> createState() => _EquipmentsListScreenState();
}

class _EquipmentsListScreenState extends State<EquipmentsListScreen> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.equipments.isEmpty) {
      final pagination = cubit.state.equipmentPagination;
      cubit.getEquipments(
        name: pagination.name,
        rarity: pagination.rarity,
        isFavorite: pagination.isFavorite,
        createdBy: pagination.createdBy,
        limit: 50,
        offset: 0,
      );
    }
  }

  void _loadMore() {
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.isLoading ||
        cubit.state.equipmentPagination.total <=
            cubit.state.equipments.length) {
      return;
    }
    final pagination = cubit.state.equipmentPagination;
    cubit.getEquipments(
      name: pagination.name,
      rarity: pagination.rarity,
      isFavorite: pagination.isFavorite,
      createdBy: pagination.createdBy,
      offset: cubit.state.equipments.length,
      limit: 50,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Equipment',
      showBackButton: true,
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<ExerciseCubit, ExerciseState>(
          listenWhen: (previous, current) =>
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null,
          listener: (context, state) {
            if (state.isLoading || state.error == null) {
              return;
            }
            AppSnackBar.showError(context, state.error!.description);
          },
          builder: (context, state) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                EquipmentsSearchForm(
                  isLoading: state.isLoading,
                  initialName: state.equipmentPagination.name,
                  initialRarity: state.equipmentPagination.rarity,
                  initialIsFavorite: state.equipmentPagination.isFavorite,
                  initialCreatedBy: state.equipmentPagination.createdBy,
                  onSubmit:
                      ({
                        required String name,
                        required EquipmentRarity? rarity,
                        required bool isFavorite,
                        required CreatedBy? createdBy,
                      }) {
                        context.read<ExerciseCubit>().getEquipments(
                          name: name,
                          rarity: rarity,
                          isFavorite: isFavorite,
                          createdBy: createdBy,
                          limit: 50,
                          offset: 0,
                        );
                      },
                ),
                SizedBox(height: sizes.inputSpacing),
                Expanded(
                  child: EquipmentsGrid(
                    isLoading: state.isLoading,
                    hasMore:
                        state.equipmentPagination.total >
                        state.equipments.length,
                    onLoadMore: _loadMore,
                    equipments: state.equipments,
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('equipment-add'),
        tooltip: 'Create equipment',
        onPressed: () {
          showAppModal(
            context: context,
            builder: (_) => const CreateEquipmentModal(),
          );
        },
      ),
    );
  }
}
