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

import '../../../utils/debouncer.dart';
import 'live_search_field.dart';

/// Shared state/lifecycle helper for live-debounced search forms.
///
/// Owns [searchNameController], [searchDebouncer], and duplicate-submission
/// suppression so individual search forms only declare their discrete filters
/// and submit callback.
mixin LiveSearchFormMixin<T extends StatefulWidget> on State<T> {
  final TextEditingController searchNameController = TextEditingController();
  final Debouncer searchDebouncer = Debouncer();
  String? _lastSubmittedSignature;
  final Set<String> _recentSubmittedSignatures = <String>{};
  static const int _maxRecentSubmittedSignatures = 32;

  String get searchName => searchNameController.text;
  bool get canSubmitSearch => true;

  String searchSignature();
  void dispatchSearchSubmit();

  void initLiveSearch(String initialName) {
    searchNameController.text = initialName;
    _lastSubmittedSignature = searchSignature();
  }

  /// Syncs [searchNameController] when the parent's initial name changes.
  ///
  /// Callers should call `resetSubmittedSignature(searchSignature())` after
  /// syncing all other filter fields so the stored signature stays complete.
  bool syncSearchName(String oldInitialName, String newInitialName) {
    if (oldInitialName != newInitialName && newInitialName != searchName) {
      searchDebouncer.cancel();
      searchNameController.value = TextEditingValue(
        text: newInitialName,
        selection: TextSelection.collapsed(offset: newInitialName.length),
      );
      return true;
    }
    return false;
  }

  /// Returns true when [incomingSignature] matches a recent submission from
  /// this form (consuming that entry), so echoed parent rebuilds do not
  /// overwrite newer local edits or cancel a pending debounce.
  bool isEchoedSubmit(String incomingSignature) =>
      _recentSubmittedSignatures.remove(incomingSignature);

  void resetSubmittedSignature([String? signature]) {
    _lastSubmittedSignature = signature;
    _recentSubmittedSignatures.clear();
  }

  void _recordSubmittedSignature(String signature) {
    _recentSubmittedSignatures.remove(signature);
    _recentSubmittedSignatures.add(signature);
    while (_recentSubmittedSignatures.length > _maxRecentSubmittedSignatures) {
      _recentSubmittedSignatures.remove(_recentSubmittedSignatures.first);
    }
  }

  void submitSearch({bool force = false}) {
    if (!mounted || !canSubmitSearch) return;
    final signature = searchSignature();
    if (!force && signature == _lastSubmittedSignature) return;
    _lastSubmittedSignature = signature;
    _recordSubmittedSignature(signature);
    dispatchSearchSubmit();
  }

  void applyFilterChange(VoidCallback mutate, {VoidCallback? afterSetState}) {
    searchDebouncer.cancel();
    setState(mutate);
    afterSetState?.call();
    submitSearch();
  }

  Widget buildLiveSearchField({
    Key? inputKey,
    required String hintText,
    bool enabled = true,
    ValueChanged<String>? onNameChanged,
  }) => LiveSearchField(
    inputKey: inputKey,
    controller: searchNameController,
    enabled: enabled,
    hintText: hintText,
    onCleared: () {
      searchDebouncer.cancel();
      onNameChanged?.call('');
      submitSearch();
    },
    onChanged: (value) {
      onNameChanged?.call(value);
      searchDebouncer.run(submitSearch);
    },
    onSubmitted: (_) {
      searchDebouncer.cancel();
      submitSearch(force: true);
    },
  );

  @override
  void dispose() {
    searchDebouncer.dispose();
    searchNameController.dispose();
    super.dispose();
  }
}
