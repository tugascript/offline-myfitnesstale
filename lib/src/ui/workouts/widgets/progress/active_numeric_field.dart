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

class ActiveNumericField extends StatelessWidget {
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

  void _selectAll() {
    if (controller.text.isEmpty) return;
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextFormField(
          key: fieldKey,
          controller: controller,
          focusNode: focusNode,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          textInputAction: textInputAction,
          isLoading: isLoading,
          filled: true,
          labelText: labelText,
          hintText: hintText,
          prefixIcon: prefixIcon,
          suffixIcon: suffixIcon,
          onTap: _selectAll,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted,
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
                  key: decrementKey,
                  label: decrementLabel,
                  semanticLabel: decrementSemanticLabel,
                  enabled: !isLoading && canDecrement,
                  onStep: onDecrement,
                ),
              ),
              Container(width: 1, height: 44, color: colors.borderSubtle),
              Expanded(
                child: _RepeatableNudgeButton(
                  key: incrementKey,
                  label: incrementLabel,
                  semanticLabel: incrementSemanticLabel,
                  enabled: !isLoading && canIncrement,
                  onStep: onIncrement,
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
            constraints: const BoxConstraints(minHeight: 44),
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
