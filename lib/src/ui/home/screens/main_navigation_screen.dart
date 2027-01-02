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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../../macros/screens/macro_tracker_screen.dart';
import '../../workout_plans/screens/current_workout_plan_screen.dart';
import '../view_models/backup_cubit.dart';
import '../view_models/profile_cubit.dart';
import '../view_models/states/profile_state.dart';
import './home_screen.dart';
import './profile/create_profile_button_screen.dart';
import './profile/profile_screen.dart';

sealed class _PageBuilder {
  static int get pagesCount => _pages.length;

  static final List<Widget Function()> _pages = [
    () => const HomeScreen(),
    () => const CurrentWorkoutPlanScreen(),
    () => const MacroTrackerScreen(),
    () => const ProfileScreen(),
  ];

  static final Map<int, Widget> _builtPages = {};

  static Widget getPage(
    int index, {
    required bool isVisible,
    int macroGoalPromptTrigger = 0,
  }) {
    // Rebuild visibility-aware tabs so their cached State sees tab activation.
    if (index == 1) {
      return CurrentWorkoutPlanScreen(isVisible: isVisible);
    }
    if (index == 2) {
      return MacroTrackerScreen(
        isVisible: isVisible,
        goalPromptTrigger: macroGoalPromptTrigger,
      );
    }
    if (_builtPages.containsKey(index)) {
      return _builtPages[index]!;
    }

    _builtPages[index] = _pages[index]();
    return _builtPages[index]!;
  }

  static void clearBuiltPages() {
    _builtPages.clear();
  }
}

class MainNavigationScreen extends StatefulWidget {
  static const name = "main_navigation";

  final Object? homeResetToken;

  const MainNavigationScreen({super.key, this.homeResetToken});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  int _macroTabTapCount = 0;
  final Set<int> _visitedIndices = {0};
  bool _backupCheckTriggered = false;

  bool _shouldRedirectToOnboarding(ProfileState state) =>
      !state.isLoading &&
      state.profile == null &&
      ((state.isInitiated && state.error == null) ||
          state.onboardingDraft != null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<ProfileCubit>().state;
      if (_shouldRedirectToOnboarding(state)) {
        GoRouter.maybeOf(context)?.go(Routes.onboarding.name);
        return;
      }
      if (state.profile != null && !state.isLoading) {
        _triggerBackupReconcileIfNeeded(isStartup: true);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MainNavigationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.homeResetToken != null &&
        !identical(widget.homeResetToken, oldWidget.homeResetToken) &&
        _currentIndex != 0) {
      setState(() {
        _visitedIndices.add(0);
        _currentIndex = 0;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _PageBuilder.clearBuiltPages();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final profileState = context.read<ProfileCubit>().state;
      if (profileState.profile != null && !profileState.isLoading) {
        _triggerBackupReconcileIfNeeded();
      }
    }
  }

  void _triggerBackupReconcileIfNeeded({bool isStartup = false}) {
    if (isStartup && _backupCheckTriggered) return;
    try {
      final backupCubit = context.read<BackupCubit>();
      if (backupCubit.state.isBusy) return;
      if (isStartup) {
        _backupCheckTriggered = true;
        backupCubit.initializeAndCheckDueBackup();
      } else {
        backupCubit.handleAppResumed();
      }
    } on ProviderNotFoundException {
      // Widget tests without BackupCubit in scope can skip background backup checks.
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileCubit, ProfileState>(
      listener: (context, state) {
        if (_shouldRedirectToOnboarding(state)) {
          GoRouter.maybeOf(context)?.go(Routes.onboarding.name);
        }
        if (state.profile != null &&
            !state.isLoading &&
            !_backupCheckTriggered) {
          _triggerBackupReconcileIfNeeded(isStartup: true);
        }
      },
      builder: (context, state) {
        final hasStartupError =
            state.profile == null &&
            state.error != null &&
            state.onboardingDraft == null;
        final isHomeLoading =
            !hasStartupError &&
            (!state.isInitiated || (state.isLoading && state.profile == null));

        if (!hasStartupError &&
            !isHomeLoading &&
            !state.isLoading &&
            state.profile == null) {
          return const CreateProfileButtonScreen();
        }

        if (!hasStartupError &&
            !isHomeLoading &&
            !state.isLoading &&
            state.profile != null &&
            !_backupCheckTriggered) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _triggerBackupReconcileIfNeeded(isStartup: true);
            }
          });
        }
        final activeIndex = isHomeLoading ? 0 : _currentIndex;

        // design-system-allow: root navigation shell
        return Scaffold(
          body: IndexedStack(
            index: activeIndex,
            children: List.generate(_PageBuilder.pagesCount, (index) {
              if (_visitedIndices.contains(index)) {
                return TickerMode(
                  enabled: activeIndex == index,
                  child: _PageBuilder.getPage(
                    index,
                    isVisible: activeIndex == index,
                    macroGoalPromptTrigger: _macroTabTapCount,
                  ),
                );
              }
              return const SizedBox.shrink();
            }),
          ),
          bottomNavigationBar: AppBottomNavBar(
            barKey: const ValueKey('main-bottom-navigation'),
            currentIndex: activeIndex,
            onTap: (index) {
              if (isHomeLoading) return;
              setState(() {
                _visitedIndices.add(index);
                _currentIndex = index;
                if (index == 2) {
                  _macroTabTapCount++;
                }
              });
            },
            items: const [
              AppBottomNavItem.svg(
                label: 'Home',
                svgAssetPath: 'assets/svgs/navigation/nav_home.svg',
              ),
              AppBottomNavItem.svg(
                label: 'Plan',
                svgAssetPath: 'assets/svgs/navigation/nav_plan.svg',
              ),
              AppBottomNavItem.svg(
                label: 'Macros',
                svgAssetPath: 'assets/svgs/navigation/nav_macros.svg',
              ),
              AppBottomNavItem.svg(
                label: 'Profile',
                svgAssetPath: 'assets/svgs/navigation/nav_profile.svg',
              ),
            ],
          ),
        );
      },
    );
  }
}
