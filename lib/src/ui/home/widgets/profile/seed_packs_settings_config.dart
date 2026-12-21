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

import 'dart:async';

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
import '../../view_models/backup_cubit.dart';
import '../../view_models/profile_cubit.dart';
import '../../view_models/states/backup_state.dart';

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

  String? _dependencyNote(
    SeedPack pack, {
    required Set<SeedPack> installedPacks,
    required Set<SeedPack> outdatedPacks,
  }) {
    final missingDeps = pack.dependencies
        .where((dep) => !installedPacks.contains(dep))
        .toList();
    if (missingDeps.isNotEmpty) {
      final depNames = missingDeps.map((p) => p.displayTitle).join(', ');
      return 'Also installs $depNames';
    }
    final outdatedDeps = pack.dependencies
        .where(outdatedPacks.contains)
        .toList();
    if (outdatedDeps.isNotEmpty) {
      final depNames = outdatedDeps.map((p) => p.displayTitle).join(', ');
      return 'Also updates $depNames';
    }
    return null;
  }

  T? _maybeRead<T extends StateStreamableSource<Object?>>(
    BuildContext context,
  ) {
    try {
      return BlocProvider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    } on FlutterError {
      return null;
    }
  }

  Future<void> _refreshAffectedCubits({
    required SeedPack pack,
    required ExerciseCubit? exerciseCubit,
    required WorkoutCubit? workoutCubit,
    required WorkoutPlanCubit? workoutPlanCubit,
    required FoodCubit? foodCubit,
    required RecipeCubit? recipeCubit,
  }) async {
    final affectedPacks = SeedPack.expandDependencies({pack});
    final futures = <Future<void>>[];

    if (affectedPacks.contains(SeedPack.fitnessLibrary) &&
        exerciseCubit != null &&
        !exerciseCubit.isClosed) {
      futures.add(exerciseCubit.refreshAfterSeedInstall());
    }

    if (affectedPacks.contains(SeedPack.workoutsAndPlans)) {
      if (workoutCubit != null && !workoutCubit.isClosed) {
        futures.add(workoutCubit.refreshAfterSeedInstall());
      }
      if (workoutPlanCubit != null && !workoutPlanCubit.isClosed) {
        futures.add(workoutPlanCubit.refreshAfterSeedInstall());
      }
    }

    if (affectedPacks.contains(SeedPack.foods) &&
        foodCubit != null &&
        !foodCubit.isClosed) {
      futures.add(foodCubit.refreshAfterSeedInstall());
    }

    if (affectedPacks.contains(SeedPack.recipes) &&
        recipeCubit != null &&
        !recipeCubit.isClosed) {
      futures.add(recipeCubit.refreshAfterSeedInstall());
    }

    await Future.wait(futures);
  }

  Future<void> _onInstallPressed(
    BuildContext context,
    SeedPackStatusDto status,
  ) async {
    final pack = status.pack;
    final isUpdate = status.hasUpdate;
    final cubit = context.read<ProfileCubit>();
    final exerciseCubit = _maybeRead<ExerciseCubit>(context);
    final workoutCubit = _maybeRead<WorkoutCubit>(context);
    final workoutPlanCubit = _maybeRead<WorkoutPlanCubit>(context);
    final foodCubit = _maybeRead<FoodCubit>(context);
    final recipeCubit = _maybeRead<RecipeCubit>(context);

    final outcome = await cubit.installSeedPack(pack);
    switch (outcome) {
      case SeedPackInstallOutcome.skipped:
        return;
      case SeedPackInstallOutcome.installed:
        unawaited(
          _refreshAffectedCubits(
            pack: pack,
            exerciseCubit: exerciseCubit,
            workoutCubit: workoutCubit,
            workoutPlanCubit: workoutPlanCubit,
            foodCubit: foodCubit,
            recipeCubit: recipeCubit,
          ).catchError((Object _, StackTrace _) {}),
        );
        if (context.mounted) {
          AppSnackBar.showSuccess(
            context,
            '${isUpdate ? 'Updated' : 'Installed'} ${pack.displayTitle} starter pack',
          );
        }
      case SeedPackInstallOutcome.failed:
        if (context.mounted) {
          AppSnackBar.showError(
            context,
            cubit.state.error?.description ??
                'Failed to install starter data pack',
          );
        }
    }
  }

  Widget _buildContent(BuildContext context, {required bool isBackupBusy}) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final installedPacks = {
      for (final status in seedPackStatuses)
        if (status.isInstalled) status.pack,
    };
    final outdatedPacks = {
      for (final status in seedPackStatuses)
        if (status.hasUpdate) status.pack,
    };
    final isBusy = isLoading || installingSeedPack != null || isBackupBusy;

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
        if (installingSeedPack != null) ...[
          SizedBox(height: sizes.halfSpacing),
          const AppLinearProgressBar(
            value: null,
            semanticsLabel: 'Installing starter data pack',
          ),
        ],
        SizedBox(height: sizes.halfSpacing),
        if (seedPackStatuses.isEmpty)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.halfSpacing,
            children: [
              Text(
                'Starter data pack status is unavailable.',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textSubtle,
                ),
              ),
              AppOutlinedButton(
                key: const ValueKey('settings-retry-seed-status'),
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: isBusy
                    ? null
                    : () =>
                          context.read<ProfileCubit>().reloadSeedPackStatuses(),
              ),
            ],
          )
        else
          for (var i = 0; i < seedPackStatuses.length; i++) ...[
            if (i > 0) SizedBox(height: sizes.halfSpacing),
            _SeedPackRow(
              status: seedPackStatuses[i],
              title: seedPackStatuses[i].pack.displayTitle,
              description: seedPackStatuses[i].pack.displayDescription,
              dependencyNote: seedPackStatuses[i].isUpToDate
                  ? null
                  : _dependencyNote(
                      seedPackStatuses[i].pack,
                      installedPacks: installedPacks,
                      outdatedPacks: outdatedPacks,
                    ),
              isInstallingThis: installingSeedPack == seedPackStatuses[i].pack,
              isBusy: isBusy,
              onInstall: () => _onInstallPressed(context, seedPackStatuses[i]),
            ),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final backupCubit = _maybeRead<BackupCubit>(context);
    if (backupCubit == null) {
      return _buildContent(context, isBackupBusy: false);
    }
    return BlocSelector<BackupCubit, BackupState, bool>(
      selector: (state) => state.isBusy,
      builder: (context, isBackupBusy) =>
          _buildContent(context, isBackupBusy: isBackupBusy),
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

    final action = status.isUpToDate
        ? AppBadge(
            key: ValueKey('settings-installed-seed-${status.pack.value}'),
            label: 'Installed',
            icon: Icons.check,
            color: colors.success,
            isCompact: true,
          )
        : AppOutlinedButton(
            key: ValueKey('settings-install-seed-${status.pack.value}'),
            label: isInstallingThis
                ? (status.hasUpdate ? 'Updating...' : 'Installing...')
                : (status.hasUpdate ? 'Update' : 'Install'),
            icon: status.hasUpdate
                ? Icons.system_update_alt_outlined
                : Icons.download_outlined,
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
                  alignment: status.isUpToDate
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
