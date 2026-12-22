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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/profile_cubit.dart';
import './height_input.dart';

final class _FormData {
  Units units;
  ThemeType themeMode;
  String name;
  int height;
  Gender gender;
  DateTime birthday;
  Set<SeedPack> seedPacks;
  bool notificationsOn;

  _FormData({
    required this.units,
    required this.themeMode,
    required this.name,
    required this.height,
    required this.gender,
    required this.birthday,
    required this.seedPacks,
    required this.notificationsOn,
  });
}

class OnboardingForm extends StatefulWidget {
  final Units initialUnits;
  final ThemeType initialThemeMode;
  final String initialName;
  final int initialHeight;
  final Gender initialGender;
  final DateTime initialBirthday;
  final Set<SeedPack> initialSeedPacks;
  final bool initialNotificationsOn;
  final void Function({
    required Units units,
    required ThemeType theme,
    required String name,
    required int height,
    required Gender gender,
    required DateTime birthday,
    required Set<SeedPack> seedPacks,
    required bool notificationsOn,
  })
  onSubmit;
  final String submitButtonLabel;
  final bool isLoading;

  const OnboardingForm({
    super.key,
    required this.initialUnits,
    required this.initialThemeMode,
    required this.initialName,
    required this.initialHeight,
    required this.initialGender,
    required this.initialBirthday,
    this.initialSeedPacks = SeedPack.all,
    required this.initialNotificationsOn,
    required this.onSubmit,
    required this.submitButtonLabel,
    required this.isLoading,
  });

  @override
  State<OnboardingForm> createState() => _OnboardingFormState();
}

class _OnboardingFormState extends State<OnboardingForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _birthdayController = TextEditingController();
  late final _FormData _data;
  bool _isRequestingPermission = false;

  @override
  void initState() {
    super.initState();
    _data = _FormData(
      units: widget.initialUnits,
      themeMode: widget.initialThemeMode,
      name: widget.initialName,
      height: widget.initialHeight,
      gender: widget.initialGender,
      birthday: widget.initialBirthday,
      seedPacks: SeedPack.expandDependencies(widget.initialSeedPacks),
      notificationsOn: widget.initialNotificationsOn,
    );
    _nameController.text = _data.name;
    _birthdayController.text =
        "${_data.birthday.day}/${_data.birthday.month}/${_data.birthday.year}";
  }

  void _toggleSeedPack(SeedPack pack, bool enabled) {
    setState(() {
      if (enabled) {
        _data.seedPacks = SeedPack.expandDependencies({
          ..._data.seedPacks,
          pack,
        });
      } else {
        final next = {..._data.seedPacks}..remove(pack);
        final queue = <SeedPack>[pack];
        while (queue.isNotEmpty) {
          final current = queue.removeLast();
          for (final dependent in current.dependents) {
            if (next.remove(dependent)) {
              queue.add(dependent);
            }
          }
        }
        _data.seedPacks = next;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _birthdayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final cubit = context.read<ProfileCubit>();

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSection(
            title: 'Settings',
            icon: Icons.settings,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDropdown<Units>(
                  filled: true,
                  isLoading: widget.isLoading,
                  value: _data.units,
                  emptyLabel: '',
                  showEmptyValue: false,
                  labelText: 'Units',
                  items: Units.values,
                  prefixIcon: Icon(Icons.straighten, size: sizes.bodyIconSize),
                  labelBuilder: (units) => units == Units.imperial
                      ? 'Imperial (lbs, ft)'
                      : 'Metric (kg, cm)',
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _data.units = value;
                        cubit.changeSystem(
                          theme: _data.themeMode,
                          units: value,
                          notificationsOn: _data.notificationsOn,
                        );
                      });
                    }
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.units = value;
                      });
                    }
                  },
                ),
                SizedBox(height: sizes.halfSpacing),
                AppDropdown<ThemeType>(
                  filled: true,
                  isLoading: widget.isLoading,
                  value: _data.themeMode,
                  emptyLabel: '',
                  showEmptyValue: false,
                  labelText: 'Theme',
                  items: ThemeType.values,
                  prefixIcon: Icon(Icons.palette, size: sizes.bodyIconSize),
                  labelBuilder: _getThemeDisplayName,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _data.themeMode = value;
                        cubit.changeSystem(
                          theme: value,
                          units: _data.units,
                          notificationsOn: _data.notificationsOn,
                        );
                      });
                    }
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.themeMode = value;
                      });
                    }
                  },
                ),
                SizedBox(height: sizes.halfSpacing),
                AppSwitchTile(
                  contentPadding: EdgeInsets.zero,
                  title: 'Allow Notifications',
                  titleStyle: TextStyle(fontSize: sizes.subtitleFontSize),
                  value: _data.notificationsOn,
                  thumbSize: sizes.subtitleFontSize,
                  enabled: !widget.isLoading && !_isRequestingPermission,
                  onChanged: (bool value) async {
                    if (widget.isLoading || _isRequestingPermission) return;
                    if (!value) {
                      setState(() => _data.notificationsOn = false);
                      return;
                    }

                    setState(() => _isRequestingPermission = true);
                    final granted = await cubit.requestNotificationPermission();
                    if (!mounted) return;

                    setState(() {
                      _isRequestingPermission = false;
                      _data.notificationsOn = granted;
                    });
                    if (!granted && context.mounted) {
                      AppSnackBar.showError(
                        context,
                        cubit.state.error?.description ?? 'Permission denied. Please enable notifications in settings.',
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppFormSection(
            title: 'Profile',
            icon: Icons.person_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextFormField(
                  filled: true,
                  isLoading: widget.isLoading,
                  controller: _nameController,
                  labelText: 'Name',
                  textInputAction: TextInputAction.next,
                  prefixIcon: Icon(
                    Icons.person_outline,
                    size: sizes.bodyIconSize,
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                  onChanged: (value) {
                    setState(() {
                      _data.name = value;
                    });
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.name = value;
                      });
                    }
                  },
                  onFieldSubmitted: (_) {
                    // Move focus to next field instead of submitting form
                    FocusScope.of(context).nextFocus();
                  },
                ),
                SizedBox(height: sizes.halfSpacing),
                HeightInput(
                  isLoading: widget.isLoading,
                  initialHeight: _data.height,
                  isMetric: _data.units == Units.metric,
                  onChanged: (int cm) {
                    if (widget.isLoading) return;

                    setState(() {
                      _data.height = cm;
                    });
                  },
                  onSaved: (int cm) {
                    if (widget.isLoading) return;

                    setState(() {
                      _data.height = cm;
                    });
                  },
                ),
                SizedBox(height: sizes.halfSpacing),
                AppDatePickerField(
                  filled: true,
                  controller: _birthdayController,
                  labelText: 'Birthday',
                  displayValue: _birthdayController.text,
                  prefixIcon: Icons.cake_outlined,
                  isLoading: widget.isLoading,
                  initialDate: _data.birthday,
                  firstDate: DateTime.now().subtract(
                    Duration(days: (365.25 * 125).floor()),
                  ),
                  lastDate: DateTime.now().subtract(
                    Duration(days: (365.25 * 16).floor()),
                  ),
                  onDateSelected: (picked) {
                    if (picked != _data.birthday) {
                      setState(() {
                        _data.birthday = picked;
                        _birthdayController.text =
                            "${picked.day}/${picked.month}/${picked.year}";
                      });
                    }
                  },
                ),
                SizedBox(height: sizes.halfSpacing),
                AppDropdown<Gender>(
                  filled: true,
                  isLoading: widget.isLoading,
                  value: _data.gender,
                  emptyLabel: '',
                  showEmptyValue: false,
                  labelText: 'Gender',
                  items: Gender.values,
                  prefixIcon: Icon(
                    Icons.people_outline,
                    size: sizes.bodyIconSize,
                  ),
                  labelBuilder: (gender) =>
                      "${gender.name[0].toUpperCase()}${gender.name.substring(1)}",
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _data.gender = value;
                      });
                    }
                  },
                  onSaved: (value) {
                    if (value != null) {
                      setState(() {
                        _data.gender = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppFormSection(
            title: 'Initial Data',
            icon: Icons.inventory_2_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSwitchTile(
                  key: const ValueKey('onboarding-seed-fitness-library'),
                  contentPadding: EdgeInsets.zero,
                  title: SeedPack.fitnessLibrary.displayTitle,
                  subtitle: SeedPack.fitnessLibrary.displayDescription,
                  titleStyle: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    color: widget.isLoading ? context.appColors.disabled : null,
                  ),
                  value: _data.seedPacks.contains(SeedPack.fitnessLibrary),
                  thumbSize: sizes.subtitleFontSize,
                  enabled: !widget.isLoading,
                  onChanged: (checked) =>
                      _toggleSeedPack(SeedPack.fitnessLibrary, checked),
                ),
                SizedBox(height: sizes.halfSpacing),
                AppSwitchTile(
                  key: const ValueKey('onboarding-seed-workouts-and-plans'),
                  contentPadding: EdgeInsets.zero,
                  title: SeedPack.workoutsAndPlans.displayTitle,
                  subtitle: SeedPack.workoutsAndPlans.displayDescription,
                  titleStyle: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    color: widget.isLoading ? context.appColors.disabled : null,
                  ),
                  value: _data.seedPacks.contains(SeedPack.workoutsAndPlans),
                  thumbSize: sizes.subtitleFontSize,
                  enabled: !widget.isLoading,
                  onChanged: (checked) =>
                      _toggleSeedPack(SeedPack.workoutsAndPlans, checked),
                ),
                SizedBox(height: sizes.halfSpacing),
                AppSwitchTile(
                  key: const ValueKey('onboarding-seed-foods'),
                  contentPadding: EdgeInsets.zero,
                  title: SeedPack.foods.displayTitle,
                  subtitle: SeedPack.foods.displayDescription,
                  titleStyle: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    color: widget.isLoading ? context.appColors.disabled : null,
                  ),
                  value: _data.seedPacks.contains(SeedPack.foods),
                  thumbSize: sizes.subtitleFontSize,
                  enabled: !widget.isLoading,
                  onChanged: (checked) =>
                      _toggleSeedPack(SeedPack.foods, checked),
                ),
                SizedBox(height: sizes.halfSpacing),
                AppSwitchTile(
                  key: const ValueKey('onboarding-seed-recipes'),
                  contentPadding: EdgeInsets.zero,
                  title: SeedPack.recipes.displayTitle,
                  subtitle: SeedPack.recipes.displayDescription,
                  titleStyle: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    color: widget.isLoading ? context.appColors.disabled : null,
                  ),
                  value: _data.seedPacks.contains(SeedPack.recipes),
                  thumbSize: sizes.subtitleFontSize,
                  enabled: !widget.isLoading,
                  onChanged: (checked) =>
                      _toggleSeedPack(SeedPack.recipes, checked),
                ),
                SizedBox(height: sizes.halfSpacing),
                Text(
                  'You can install any skipped packs later in Profile → Settings.',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: context.appColors.textSubtle,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.betweenSpacing),
          AppElevatedButton(
            key: const ValueKey('onboarding-submit'),
            isLoading: widget.isLoading || _isRequestingPermission,
            icon: Icons.check,
            label: widget.submitButtonLabel,
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                _formKey.currentState!.save();
                widget.onSubmit(
                  units: _data.units,
                  theme: _data.themeMode,
                  name: _nameController.text,
                  gender: _data.gender,
                  height: _data.height,
                  birthday: _data.birthday,
                  seedPacks: Set<SeedPack>.unmodifiable(_data.seedPacks),
                  notificationsOn: _data.notificationsOn,
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

String _getThemeDisplayName(ThemeType theme) {
  switch (theme) {
    case ThemeType.light:
      return "Light";
    case ThemeType.dark:
      return "Dark";
    case ThemeType.system:
      return "System";
  }
}
