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

import '../../tokens/build_context_tokens.dart';
import '../surfaces/app_callout.dart';
import 'app_confirmation_dialog.dart';
import 'app_modal.dart';

/// Wraps [AppModal] with busy-state pop blocking, optional dirty-close discard
/// confirmation, and an optional danger [AppCallout] banner at the top of the
/// modal body.
class AppGuardedModal extends StatefulWidget {
  final String title;
  final IconData? icon;
  final Key? closeButtonKey;
  final bool isBusy;
  final bool isDirty;
  final String? errorMessage;
  final Key? errorKey;
  final bool scrollable;
  final double? maxWidth;
  final bool compact;
  final Widget child;

  const AppGuardedModal({
    super.key,
    required this.title,
    this.icon,
    this.closeButtonKey,
    this.isBusy = false,
    this.isDirty = false,
    this.errorMessage,
    this.errorKey,
    this.scrollable = true,
    this.maxWidth,
    this.compact = false,
    required this.child,
  });

  @override
  State<AppGuardedModal> createState() => _AppGuardedModalState();
}

class _AppGuardedModalState extends State<AppGuardedModal> {
  bool _allowPop = false;
  bool _isConfirmingDiscard = false;

  Future<void> _confirmDiscardAndPop() async {
    if (_isConfirmingDiscard || !mounted) return;
    _isConfirmingDiscard = true;
    try {
      final discard = await showAppConfirmationDialog(
        context: context,
        title: 'Discard changes?',
        content: 'You have unsaved changes. Discard them?',
        confirmLabel: 'Discard',
        isDestructive: true,
      );
      if (discard == true && mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } finally {
      _isConfirmingDiscard = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return PopScope(
      canPop: _allowPop || (!widget.isBusy && !widget.isDirty),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || widget.isBusy) return;
        if (widget.isDirty) {
          _confirmDiscardAndPop();
        }
      },
      child: AppModal(
        title: widget.title,
        icon: widget.icon,
        closeButtonKey: widget.closeButtonKey,
        canClose: !widget.isBusy,
        scrollable: widget.scrollable,
        maxWidth: widget.maxWidth,
        compact: widget.compact,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.errorMessage case final errorMessage?) ...[
              AppCallout(
                key: widget.errorKey,
                tone: AppCalloutTone.danger,
                icon: Icons.error_outline,
                message: errorMessage,
              ),
              SizedBox(height: sizes.spacing),
            ],
            widget.child,
          ],
        ),
      ),
    );
  }
}
