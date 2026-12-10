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

import '../../../../data/utils/backup_passkey.dart';
import '../../../core/design_system/design_system.dart';

class ImportPasswordModal extends StatefulWidget {
  final String fileName;
  final String? errorMessage;

  const ImportPasswordModal({
    super.key,
    required this.fileName,
    this.errorMessage,
  });

  @override
  State<ImportPasswordModal> createState() => _ImportPasswordModalState();
}

class _ImportPasswordModalState extends State<ImportPasswordModal> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _onSubmit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_passwordController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppModal(
      title: 'Unlock Backup',
      icon: Icons.lock_open_outlined,
      maxWidth: sizes.modalMaxWidth,
      child: Form(
        key: _formKey,
        child: Column(
          key: const ValueKey('import-password-modal'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the password for ${widget.fileName} to decrypt and restore your data.',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textMuted,
              ),
            ),
            if (widget.errorMessage != null) ...[
              SizedBox(height: sizes.halfSpacing),
              Text(
                widget.errorMessage!,
                key: const ValueKey('import-password-error'),
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            SizedBox(height: sizes.inputSpacing),
            AppTextFormField(
              key: const ValueKey('import-password-input'),
              controller: _passwordController,
              labelText: 'Backup Password',
              hintText: 'Enter password',
              isLoading: false,
              filled: true,
              obscureText: true,
              showObscureToggle: true,
              obscureToggleKey: const ValueKey('import-password-visibility'),
              obscureToggleIconSize: sizes.bodyIconSize,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _onSubmit(),
              prefixIcon: Icon(Icons.key, size: sizes.bodyIconSize),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter the backup password';
                }
                if (isBackupPasskeyTooLong(value)) {
                  return 'Password must be at most $backupPasskeyMaxBytes bytes';
                }
                return null;
              },
            ),
            SizedBox(height: sizes.inputSpacing),
            AppSaveButtons(
              isLoading: false,
              onCancel: () => Navigator.of(context).pop(),
              onSave: _onSubmit,
            ),
          ],
        ),
      ),
    );
  }
}
