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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';

class ActiveNumericField extends StatefulWidget {
  final Key? fieldKey;
  final Key? decrementKey;
  final Key? incrementKey;
  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final void Function(String)? onChanged;
  final void Function(String)? onFieldSubmitted;
  final String decrementLabel;
  final String incrementLabel;
  final String decrementSemanticLabel;
  final String incrementSemanticLabel;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final bool canDecrement;
  final bool canIncrement;
  final bool isLoading;

  const ActiveNumericField({
    super.key,
    this.fieldKey,
    this.decrementKey,
    this.incrementKey,
    required this.controller,
    required this.labelText,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.textInputAction,
    this.focusNode,
    this.onChanged,
    this.onFieldSubmitted,
    required this.decrementLabel,
    required this.incrementLabel,
    required this.decrementSemanticLabel,
    required this.incrementSemanticLabel,
    required this.onDecrement,
    required this.onIncrement,
    this.canDecrement = true,
    this.canIncrement = true,
    this.isLoading = false,
  });

  @override
  State<ActiveNumericField> createState() => _ActiveNumericFieldState();
}

class _ActiveNumericFieldState extends State<ActiveNumericField> {
  FocusNode? _ownedFocusNode;
  bool _hadFocus = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _hadFocus = _effectiveFocusNode.hasFocus;
    _effectiveFocusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant ActiveNumericField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChanged);
      if (widget.focusNode != null) {
        _ownedFocusNode?.dispose();
        _ownedFocusNode = null;
      }
      _hadFocus = _effectiveFocusNode.hasFocus;
      _effectiveFocusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    (widget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChanged);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    final hasFocus = _effectiveFocusNode.hasFocus;
    if (hasFocus && !_hadFocus && widget.controller.text.isNotEmpty) {
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    }
    _hadFocus = hasFocus;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextFormField(
          key: widget.fieldKey,
          controller: widget.controller,
          focusNode: _effectiveFocusNode,
          keyboardType: widget.keyboardType,
          inputFormatters: widget.inputFormatters,
          textInputAction: widget.textInputAction,
          isLoading: widget.isLoading,
          filled: true,
          labelText: widget.labelText,
          hintText: widget.hintText,
          prefixIcon: widget.prefixIcon,
          suffixIcon: widget.suffixIcon,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onFieldSubmitted,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceVariant,
            border: Border(
              left: BorderSide(color: colors.borderSubtle),
              right: BorderSide(color: colors.borderSubtle),
              bottom: BorderSide(color: colors.borderSubtle),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _RepeatableNudgeButton(
                  key: widget.decrementKey,
                  label: widget.decrementLabel,
                  semanticLabel: widget.decrementSemanticLabel,
                  enabled: !widget.isLoading && widget.canDecrement,
                  onStep: widget.onDecrement,
                ),
              ),
              Container(
                width: 1,
                height: sizes.minTapTarget,
                color: colors.borderSubtle,
              ),
              Expanded(
                child: _RepeatableNudgeButton(
                  key: widget.incrementKey,
                  label: widget.incrementLabel,
                  semanticLabel: widget.incrementSemanticLabel,
                  enabled: !widget.isLoading && widget.canIncrement,
                  onStep: widget.onIncrement,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RepeatableNudgeButton extends StatefulWidget {
  final String label;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onStep;

  const _RepeatableNudgeButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.enabled,
    required this.onStep,
  });

  @override
  State<_RepeatableNudgeButton> createState() => _RepeatableNudgeButtonState();
}

class _RepeatableNudgeButtonState extends State<_RepeatableNudgeButton> {
  Timer? _holdDelayTimer;
  Timer? _repeatTimer;

  @override
  void didUpdateWidget(covariant _RepeatableNudgeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _cancelTimers();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  void _cancelTimers() {
    _holdDelayTimer?.cancel();
    _holdDelayTimer = null;
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  void _triggerStep() {
    if (!widget.enabled) return;
    HapticFeedback.selectionClick();
    widget.onStep();
  }

  void _startHold() {
    if (!widget.enabled) return;
    _cancelTimers();
    _holdDelayTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || !widget.enabled) return;
      _triggerStep();
      _repeatTimer = Timer.periodic(const Duration(milliseconds: 110), (_) {
        if (!mounted || !widget.enabled) {
          _cancelTimers();
          return;
        }
        _triggerStep();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: widget.enabled ? (_) => _startHold() : null,
        onLongPressEnd: (_) => _cancelTimers(),
        onLongPressCancel: _cancelTimers,
        child: InkWell(
          borderRadius: BorderRadius.zero,
          onTap: widget.enabled ? _triggerStep : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: sizes.minTapTarget),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: sizes.quarterPadding),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      fontWeight: FontWeight.w700,
                      color: widget.enabled
                          ? colors.primaryEmphasis
                          : colors.disabled,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
