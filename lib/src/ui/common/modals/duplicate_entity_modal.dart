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
import '../../core/view_models/states/common_state.dart';

Future<T?> showDuplicateEntityModal<T>({
  required BuildContext context,
  required String title,
  required String originalName,
  IconData icon = Icons.copy,
  required Future<DuplicateEntityOutcome<T>> Function(String? name) onDuplicate,
}) {
  return showAppModal<T>(
    context: context,
    builder: (_) => DuplicateEntityModal<T>(
      title: title,
      originalName: originalName,
      icon: icon,
      onDuplicate: onDuplicate,
    ),
  );
}

class DuplicateEntityModal<T> extends StatefulWidget {
  final String title;
  final String originalName;
  final IconData icon;
  final Future<DuplicateEntityOutcome<T>> Function(String? name) onDuplicate;

  const DuplicateEntityModal({
    super.key,
    required this.title,
    required this.originalName,
    this.icon = Icons.copy,
    required this.onDuplicate,
  });

  @override
  State<DuplicateEntityModal<T>> createState() =>
      _DuplicateEntityModalState<T>();
}

class _DuplicateEntityModalState<T> extends State<DuplicateEntityModal<T>> {
  final _nameController = TextEditingController();
  final _hasText = ValueNotifier<bool>(false);
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_syncHasText);
  }

  void _syncHasText() {
    _hasText.value = _nameController.text.isNotEmpty;
  }

  @override
  void dispose() {
    _nameController.removeListener(_syncHasText);
    _hasText.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_errorMessage == null) return;
    setState(() {
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final trimmed = _nameController.text.trim();
    late final DuplicateEntityOutcome<T> outcome;
    try {
      outcome = await widget.onDuplicate(trimmed.isEmpty ? null : trimmed);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Failed to duplicate';
      });
      return;
    }
    if (!mounted) return;

    if (outcome.value == null) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = outcome.errorMessage ?? 'Failed to duplicate';
      });
      return;
    }

    Navigator.of(context).pop<T>(outcome.value);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final defaultName = '(Duplicated) ${widget.originalName}';

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        title: widget.title,
        icon: widget.icon,
        canClose: !_isSubmitting,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: _hasText,
              builder: (context, hasText, _) {
                return AppTextFormField(
                  key: const ValueKey('duplicate-entity-name-input'),
                  controller: _nameController,
                  filled: true,
                  maxLines: 1,
                  isLoading: _isSubmitting,
                  showClearButton: hasText,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  labelText: 'Name (optional)',
                  hintText: defaultName,
                  onChanged: (_) => _clearError(),
                  onClear: () {
                    _nameController.clear();
                    _clearError();
                  },
                );
              },
            ),
            SizedBox(height: sizes.halfSpacing),
            Text(
              'Leave blank to use "$defaultName" (auto-numbered if taken).',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
            if (_errorMessage case final errorMessage?) ...[
              SizedBox(height: sizes.spacing),
              AppCallout(
                tone: AppCalloutTone.danger,
                message: errorMessage,
                icon: Icons.error_outline,
              ),
            ],
            SizedBox(height: sizes.betweenSpacing),
            AppElevatedButton(
              key: const ValueKey('duplicate-entity-confirm'),
              isLoading: _isSubmitting,
              onPressed: _submit,
              label: 'DUPLICATE',
              icon: Icons.copy,
              fullWidth: true,
            ),
          ],
        ),
      ),
    );
  }
}
