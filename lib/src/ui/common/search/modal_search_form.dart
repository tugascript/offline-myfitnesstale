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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../controls/favorite_checkbox.dart';
import 'live_search_form_mixin.dart';

/// Imperative controller allowing modal parents to cancel pending debounced
/// searches or trigger an immediate submission (e.g. when an `extraFilter`
/// dropdown changes).
final class ModalSearchFormController {
  _ModalSearchFormState? _state;

  void cancelPending() => _state?._cancelPending();

  void submitNow({bool force = true}) => _state?._submitNow(force: force);
}

class ModalSearchForm extends StatefulWidget {
  final bool isLoading;
  final bool isLocked;
  final ModalSearchFormController? controller;
  final String initialName;
  final MuscleGroup? initialMuscleGroup;
  final bool initialIsFavorite;
  final bool showMuscleGroup;
  final Widget? extraFilter;
  final String hintText;
  final ValueChanged<String>? onNameChanged;
  final ValueChanged<bool>? onIsFavoriteChanged;
  final void Function({
    required String name,
    required MuscleGroup? muscleGroup,
    required bool isFavorite,
  })
  onSubmit;

  const ModalSearchForm({
    super.key,
    required this.isLoading,
    this.isLocked = false,
    this.controller,
    required this.initialName,
    required this.initialMuscleGroup,
    required this.initialIsFavorite,
    this.showMuscleGroup = true,
    this.extraFilter,
    this.hintText = 'Search...',
    this.onNameChanged,
    this.onIsFavoriteChanged,
    required this.onSubmit,
  });

  @override
  State<ModalSearchForm> createState() => _ModalSearchFormState();
}

class _ModalSearchFormState extends State<ModalSearchForm>
    with LiveSearchFormMixin<ModalSearchForm> {
  MuscleGroup? _muscleGroup;
  late bool _isFavorite;

  @override
  bool get canSubmitSearch => !widget.isLocked;

  @override
  String searchSignature() =>
      '${searchName.trim()}|${widget.showMuscleGroup ? _muscleGroup?.name : ''}|$_isFavorite';

  @override
  void dispatchSearchSubmit() {
    widget.onSubmit(
      name: searchName,
      muscleGroup: widget.showMuscleGroup ? _muscleGroup : null,
      isFavorite: _isFavorite,
    );
  }

  @override
  void initState() {
    super.initState();
    _muscleGroup = widget.showMuscleGroup ? widget.initialMuscleGroup : null;
    _isFavorite = widget.initialIsFavorite;
    initLiveSearch(widget.initialName);
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant ModalSearchForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller?._state, this)) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (oldWidget.showMuscleGroup && !widget.showMuscleGroup) {
      searchDebouncer.cancel();
      _muscleGroup = null;
      resetSubmittedSignature();
    } else if (!oldWidget.showMuscleGroup && widget.showMuscleGroup) {
      searchDebouncer.cancel();
      resetSubmittedSignature();
    }
  }

  @override
  void dispose() {
    if (identical(widget.controller?._state, this)) {
      widget.controller?._state = null;
    }
    super.dispose();
  }

  void _cancelPending() => searchDebouncer.cancel();

  void _submitNow({required bool force}) {
    searchDebouncer.cancel();
    submitSearch(force: force);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      children: [
        buildLiveSearchField(
          enabled: !widget.isLocked,
          hintText: widget.hintText,
          onNameChanged: widget.onNameChanged,
        ),
        SizedBox(height: sizes.halfSpacing),
        Row(
          children: [
            FavoriteCheckbox(
              enabled: !widget.isLocked,
              value: _isFavorite,
              onChanged: (value) => applyFilterChange(
                () => _isFavorite = value,
                afterSetState: () => widget.onIsFavoriteChanged?.call(value),
              ),
            ),
            SizedBox(width: sizes.halfSpacing),
            if (widget.showMuscleGroup)
              Expanded(
                child: AppDropdown<MuscleGroup>(
                  isLoading: widget.isLocked,
                  value: _muscleGroup,
                  emptyLabel: 'All Muscle Groups',
                  items: MuscleGroup.values,
                  labelBuilder: EnumDisplayNames.getMuscleGroupDisplayName,
                  onChanged: (value) =>
                      applyFilterChange(() => _muscleGroup = value),
                ),
              )
            else if (widget.extraFilter != null)
              Expanded(child: widget.extraFilter!)
            else
              const Spacer(),
          ],
        ),
      ],
    );
  }
}
