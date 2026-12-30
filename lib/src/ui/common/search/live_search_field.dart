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

import '../../core/design_system/design_system.dart';

/// Live-search text field that only rebuilds [AppTextFormField] when the
/// input transitions between empty and non-empty (keeping parent rebuilds and
/// intermediate-keystroke field rebuilds at zero).
class LiveSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;
  final Key? inputKey;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onCleared;
  final ValueChanged<String>? onSubmitted;

  const LiveSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.inputKey,
    this.enabled = true,
    this.onChanged,
    this.onCleared,
    this.onSubmitted,
  });

  @override
  State<LiveSearchField> createState() => _LiveSearchFieldState();
}

class _LiveSearchFieldState extends State<LiveSearchField> {
  late bool _hasText;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.isNotEmpty;
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(LiveSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      _hasText = widget.controller.text.isNotEmpty;
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final nextHasText = widget.controller.text.isNotEmpty;
    if (nextHasText != _hasText) {
      setState(() => _hasText = nextHasText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppTextFormField(
      key: widget.inputKey,
      controller: widget.controller,
      enabled: widget.enabled,
      isLoading: false,
      filled: false,
      hintText: widget.hintText,
      maxLines: 1,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      showClearButton: _hasText,
      onClear: () {
        widget.controller.clear();
        widget.onCleared?.call();
      },
      onChanged: widget.onChanged,
      onFieldSubmitted: (submitted) {
        widget.onSubmitted?.call(submitted);
        FocusScope.of(context).unfocus();
      },
      prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
    );
  }
}
