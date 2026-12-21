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

import '../../../../data/repositories/seeds/dtos/seed_pack_status_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../exercises/view_models/exercise_cubit.dart';
import '../../../foods/view_models/food_cubit.dart';
import '../../../recipes/view_models/recipe_cubit.dart';
import '../../../workout_plans/view_models/workout_plan_cubit.dart';
import '../../../workouts/view_models/workout_cubit.dart';
import '../../view_models/profile_cubit.dart';

class SeedPacksSettingsConfig extends StatelessWidget {
  final List<SeedPackStatusDto> seedPackStatuses;
  final SeedPack? installingSeedPack;
  final bool isLoading;

  const SeedPacksSettingsConfig({
    super.key,
    required this.seedPackStatuses,
    required this.installingSeedPack,
    required this.isLoading,
  });

  String _packTitle(SeedPack pack) => switch (pack) {
    SeedPack.fitnessLibrary => 'Fitness Library',
    SeedPack.workoutsAndPlans => 'Workouts & Plans',
    SeedPack.foods => 'Foods',
    SeedPack.recipes => 'Meals & Recipes',
  };

  String _packDescription(SeedPack pack) => switch (pack) {
    SeedPack.fitnessLibrary => 'Equipment, strength & cardio exercises',
    SeedPack.workoutsAndPlans => 'Starter strength & cardio workouts and plans',
    SeedPack.foods => 'Offline whole foods & AU/NZ/English staples',
    SeedPack.recipes => 'Starter meals built from the Foods pack',
  };

  String? _uninstalledDependencyNote(
    SeedPack pack,
    Set<SeedPack> installedPacks,
  ) {
    final missingDeps = pack.dependencies
        .where((dep) => !installedPacks.contains(dep))
        .toList();
    if (missingDeps.isEmpty) return null;
    final depNames = missingDeps.map(_packTitle).join(', ');
    return 'Also installs $depNames';
  }

  T? _maybeRead<T extends StateStreamableSource<Object?>>(
    BuildContext context,
  ) {
    try {
      return BlocProvider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _refreshAffectedCubits(
    BuildContext context,
    SeedPack pack,
  ) async {
    final affectedPacks = SeedPack.expandDependencies({pack});
    final futures = <Future<void>>[];

    if (affectedPacks.contains(SeedPack.fitnessLibrary)) {
      final exerciseCubit = _maybeRead<ExerciseCubit>(context);
      if (exerciseCubit != null) {
        futures.add(exerciseCubit.getExercises(offset: 0));
        futures.add(
          exerciseCubit.getEquipments(
            limit: exerciseCubit.state.equipmentPagination.limit,
            offset: 0,
          ),
        );
        futures.add(exerciseCubit.getSelectionEquipments());
      }
    }

    if (affectedPacks.contains(SeedPack.workoutsAndPlans)) {
      final workoutCubit = _maybeRead<WorkoutCubit>(context);
      if (workoutCubit != null) {
        futures.add(workoutCubit.getWorkouts(offset: 0));
      }
      final workoutPlanCubit = _maybeRead<WorkoutPlanCubit>(context);
      if (workoutPlanCubit != null) {
        futures.add(workoutPlanCubit.getWorkoutPlans(offset: 0));
      }
    }

    if (affectedPacks.contains(SeedPack.foods)) {
      final foodCubit = _maybeRead<FoodCubit>(context);
      if (foodCubit != null) {
        futures.add(foodCubit.getFoods(offset: 0));
      }
    }

    if (affectedPacks.contains(SeedPack.recipes)) {
      final recipeCubit = _maybeRead<RecipeCubit>(context);
      if (recipeCubit != null) {
        futures.add(recipeCubit.getRecipes(offset: 0));
      }
    }

    await Future.wait(futures);
  }

  Future<void> _onInstallPressed(BuildContext context, SeedPack pack) async {
    final cubit = context.read<ProfileCubit>();
    final success = await cubit.installSeedPack(pack);
    if (!context.mounted) return;
    if (success) {
      await _refreshAffectedCubits(context, pack);
      if (!context.mounted) return;
      AppSnackBar.showSuccess(
        context,
        'Installed ${_packTitle(pack)} starter pack',
      );
    } else {
      AppSnackBar.showError(
        context,
        cubit.state.error?.description ?? 'Failed to install starter data pack',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final installedPacks = {
      for (final status in seedPackStatuses)
        if (status.isInstalled) status.pack,
    };
    final isBusy = isLoading || installingSeedPack != null;

    return Column(
      key: const ValueKey('profile-seed-packs'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Icon(Icons.dataset_outlined, size: sizes.subtitleIconSize),
            Flexible(
              child: Text(
                ' Starter Data Packs',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        if (seedPackStatuses.isEmpty)
          Text(
            'Starter data pack status is unavailable.',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          )
        else
          for (var i = 0; i < seedPackStatuses.length; i++) ...[
            if (i > 0) SizedBox(height: sizes.halfSpacing),
            _SeedPackRow(
              status: seedPackStatuses[i],
              title: _packTitle(seedPackStatuses[i].pack),
              description: _packDescription(seedPackStatuses[i].pack),
              dependencyNote: seedPackStatuses[i].isInstalled
                  ? null
                  : _uninstalledDependencyNote(
                      seedPackStatuses[i].pack,
                      installedPacks,
                    ),
              isInstallingThis: installingSeedPack == seedPackStatuses[i].pack,
              isBusy: isBusy,
              onInstall: () =>
                  _onInstallPressed(context, seedPackStatuses[i].pack),
            ),
          ],
      ],
    );
  }
}

class _SeedPackRow extends StatelessWidget {
  final SeedPackStatusDto status;
  final String title;
  final String description;
  final String? dependencyNote;
  final bool isInstallingThis;
  final bool isBusy;
  final VoidCallback onInstall;

  const _SeedPackRow({
    required this.status,
    required this.title,
    required this.description,
    required this.dependencyNote,
    required this.isInstallingThis,
    required this.isBusy,
    required this.onInstall,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: sizes.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: sizes.quarterSpacing),
        Text(
          description,
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            color: colors.textSubtle,
          ),
        ),
        if (dependencyNote != null) ...[
          SizedBox(height: sizes.quarterSpacing),
          Text(
            dependencyNote!,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.primaryEmphasis,
            ),
          ),
        ],
      ],
    );

    final action = status.isInstalled
        ? AppBadge(
            key: ValueKey('settings-installed-seed-${status.pack.value}'),
            label: 'Installed',
            icon: Icons.check,
            color: colors.success,
            isCompact: true,
          )
        : AppOutlinedButton(
            key: ValueKey('settings-install-seed-${status.pack.value}'),
            label: 'Install',
            icon: Icons.download_outlined,
            isLoading: isInstallingThis,
            onPressed: isBusy ? null : onInstall,
          );

    return AppCard(
      padding: EdgeInsets.all(sizes.halfPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final shouldStack = constraints.maxWidth < 320 || textScale >= 1.5;
          if (shouldStack) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                SizedBox(height: sizes.halfSpacing),
                Align(
                  alignment: status.isInstalled
                      ? Alignment.centerLeft
                      : Alignment.center,
                  child: action,
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: info),
              SizedBox(width: sizes.halfSpacing),
              action,
            ],
          );
        },
      ),
    );
  }
}
