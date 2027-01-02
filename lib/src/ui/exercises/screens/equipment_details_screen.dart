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

import '../../common/common.dart';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../../data/utils/json_data.dart';
import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/exercise_cubit.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/equipments/edit_equipment_modal.dart';
import '../widgets/equipments/equipment_header_card.dart';
import '../widgets/exercises_list.dart';

const _skeletonEquipment = EquipmentDto(
  id: 0,
  name: 'Loading Equipment Name',
  rarity: EquipmentRarity.common,
  isFavorite: false,
  createdBy: CreatedBy.system,
);

const _skeletonExerciseOne = ExerciseDto(
  id: -1,
  name: 'Loading Exercise Name',
  description: '',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.push,
    muscles: TargetMuscles(primary: {}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  difficulty: Difficulty.beginner,
  createdBy: CreatedBy.system,
);

const _skeletonExerciseTwo = ExerciseDto(
  id: -2,
  name: 'Loading Exercise Name',
  description: '',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.pull,
    muscles: TargetMuscles(primary: {}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  difficulty: Difficulty.intermediate,
  createdBy: CreatedBy.system,
);

const _skeletonExerciseThree = ExerciseDto(
  id: -3,
  name: 'Loading Exercise Name',
  description: '',
  details: StrengthExerciseDetails(
    muscleGroup: MuscleGroup.legs,
    muscles: TargetMuscles(primary: {}, secondary: {}),
    weightProgress: ExerciseWeightProgress.positive,
  ),
  difficulty: Difficulty.advanced,
  createdBy: CreatedBy.system,
);

const _skeletonSelectedEquipment = SelectedEquipment(
  equipment: _skeletonEquipment,
  relatedExercises: [
    _skeletonExerciseOne,
    _skeletonExerciseTwo,
    _skeletonExerciseThree,
  ],
);

class EquipmentDetailsScreen extends StatefulWidget {
  static const name = 'equipment_details';

  final int equipmentId;

  const EquipmentDetailsScreen({super.key, required this.equipmentId});

  @override
  State<EquipmentDetailsScreen> createState() => _EquipmentDetailsScreenState();
}

class _EquipmentDetailsScreenState extends State<EquipmentDetailsScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    context.read<ExerciseCubit>().getEquipment(widget.equipmentId);
  }

  @override
  void didUpdateWidget(covariant EquipmentDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.equipmentId != widget.equipmentId) {
      context.read<ExerciseCubit>().getEquipment(widget.equipmentId);
    }
  }

  void _toggleFavorite(bool isFavorite) {
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.isLoading || _isDeleting) return;
    cubit.updateEquipmentFavorite(widget.equipmentId, !isFavorite);
  }

  Future<void> _confirmDelete(EquipmentDto equipment) async {
    if (_isDeleting) return;
    final cubit = context.read<ExerciseCubit>();
    await confirmDeleteEntityAndPop(
      context,
      title: 'Delete ${equipment.name}',
      content: 'Are you sure you want to delete this equipment? This action cannot be undone.',
      fallbackRoute: Routes.equipments.name,
      onDelete: () async {
        setState(() => _isDeleting = true);
        var deleted = false;
        try {
          deleted = await cubit.deleteEquipment(equipment.id);
          return deleted;
        } finally {
          if (!deleted && mounted) {
            setState(() => _isDeleting = false);
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (previous, current) =>
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          previous.error != current.error &&
          current.error != null,
      listener: (context, state) {
        if (state.error == null) {
          return;
        }
        AppSnackBar.showError(context, state.error!.description);
      },
      builder: (context, state) {
        final hasMatchingEquipment =
            state.selectedEquipment != null &&
            state.selectedEquipment!.equipment.id == widget.equipmentId;
        final isSkeletonLoading =
            (state.isLoading || _isDeleting) && !hasMatchingEquipment;

        if (!isSkeletonLoading && !hasMatchingEquipment) {
          return AppEntityErrorScreen(
            entityName: 'Equipment',
            errorDescription: state.error?.description,
          );
        }

        final selectedEquipment = isSkeletonLoading
            ? _skeletonSelectedEquipment
            : state.selectedEquipment!;
        final equipment = selectedEquipment.equipment;
        final relatedExercises = selectedEquipment.relatedExercises;
        return AppScaffold(
          title: isSkeletonLoading ? 'Equipment details' : equipment.name,
          homeEnabled: !(state.isLoading || _isDeleting),
          isEntity: !isSkeletonLoading,
          body: AppSkeleton(
            enabled: isSkeletonLoading,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.all(sizes.viewPadding),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EquipmentHeaderCard(
                              equipment: equipment,
                              relatedExercisesCount: relatedExercises.length,
                              onFavoriteToggle: () =>
                                  _toggleFavorite(equipment.isFavorite),
                            ),
                            SizedBox(height: sizes.betweenSpacing),
                            Text(
                              'Related Exercises',
                              style: TextStyle(
                                fontSize: sizes.titleFontSize,
                                fontWeight: FontWeight.bold,
                                color: colors.textMuted,
                              ),
                            ),
                            SizedBox(height: sizes.spacing),
                          ],
                        ),
                      ),
                      ExercisesList(
                        isLoading: isSkeletonLoading
                            ? false
                            : (state.isLoading && relatedExercises.isEmpty),
                        isLoadingMore: false,
                        exercises: relatedExercises,
                        asSliver: true,
                        emptyHeight: sizes.buttonSize * 3,
                      ),
                      if (equipment.createdBy == CreatedBy.user)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: sizes.spacing,
                              bottom: sizes.doubleSpacing,
                            ),
                            child: AppMutationButtons(
                              horizontalPadding: 0,
                              isLoading: state.isLoading || _isDeleting,
                              onEdit: () {
                                showAppModal(
                                  context: context,
                                  builder: (_) =>
                                      EditEquipmentModal(equipment: equipment),
                                );
                              },
                              onDelete: () => _confirmDelete(equipment),
                            ),
                          ),
                        )
                      else
                        SliverToBoxAdapter(
                          child: SizedBox(height: sizes.doubleSpacing),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
