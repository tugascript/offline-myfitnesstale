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

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../view_models/profile_cubit.dart';
import '../../view_models/states/profile_state.dart';
import '../../widgets/profile/profile_info.dart';
import '../../widgets/profile/settings_config.dart';

class ProfileScreen extends StatelessWidget {
  static const name = "profile";

  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppScaffold(
      title: "Profile",
      scrollable: true,
      body: BlocConsumer<ProfileCubit, ProfileState>(
        listenWhen: (previous, current) =>
            previous.isLoading && !current.isLoading && current.error != null,
        listener: (context, state) {
          final error = state.error;
          if (error == null ||
              state.profile == null ||
              state.system == null ||
              state.remindersConfig == null) {
            return;
          }

          AppSnackBar.showError(context, error.description);
        },
        buildWhen: (previous, current) {
          // Only rebuild when the profile data changes, not on minor UI updates.
          return previous.profile != current.profile ||
              previous.system != current.system ||
              previous.remindersConfig != current.remindersConfig ||
              !listEquals(
                previous.seedPackStatuses,
                current.seedPackStatuses,
              ) ||
              previous.installingSeedPack != current.installingSeedPack ||
              previous.isLoading != current.isLoading ||
              previous.error != current.error;
        },
        builder: (context, state) {
          if (state.isLoading &&
              (state.profile == null ||
                  state.system == null ||
                  state.remindersConfig == null)) {
            return AppSkeleton.detailPlaceholder();
          }

          final profile = state.profile;
          final system = state.system;
          final remindersConfig = state.remindersConfig;

          if (state.error != null &&
              (profile == null || system == null || remindersConfig == null)) {
            return AppErrorState(
              title: "Error: ${state.error}",
              icon: Icons.error,
            );
          }

          if (profile == null || system == null || remindersConfig == null) {
            return AppErrorState(
              title: "No Profile Found",
              description: "Create a profile to get started",
              icon: Icons.person_add,
              iconColor: colors.textSubtle,
            );
          }

          final isBusy = state.isLoading || state.installingSeedPack != null;
          return Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProfileInfo(
                  profile: profile,
                  system: system,
                  isLoading: isBusy,
                ),
                SizedBox(height: sizes.betweenSpacing),
                SettingsConfig(
                  profileId: profile.id,
                  isLoading: state.isLoading,
                  system: system,
                  remindersConfig: remindersConfig,
                  seedPackStatuses: state.seedPackStatuses,
                  installingSeedPack: state.installingSeedPack,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
