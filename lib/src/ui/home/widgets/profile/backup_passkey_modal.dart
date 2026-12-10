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

class BackupPasskeyModal extends StatefulWidget {
  const BackupPasskeyModal({super.key});

  @override
  State<BackupPasskeyModal> createState() => _BackupPasskeyModalState();
}

class _BackupPasskeyModalState extends State<BackupPasskeyModal> {
  final _formKey = GlobalKey<FormState>();
  final _passkeyController = TextEditingController();
  final _confirmPasskeyController = TextEditingController();

  bool _obscurePasskey = true;
  bool _obscureConfirmPasskey = true;

  @override
  void dispose() {
    _passkeyController.dispose();
    _confirmPasskeyController.dispose();
    super.dispose();
  }

  void _onSave() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_passkeyController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppModal(
      title: 'Set Backup Passkey',
      icon: Icons.lock,
      maxWidth: sizes.modalMaxWidth,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Create a passkey to encrypt your backups. You will need this passkey to restore your data.",
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textMuted,
              ),
            ),
            SizedBox(height: sizes.inputSpacing),
            AppTextFormField(
              key: const ValueKey('backup-passkey-input'),
              controller: _passkeyController,
              labelText: "Passkey",
              hintText: "Enter passkey",
              isLoading: false,
              filled: true,
              obscureText: _obscurePasskey,
              textInputAction: TextInputAction.next,
              prefixIcon: Icon(Icons.key, size: sizes.bodyIconSize),
              suffixIcon: AppIconButton(
                key: const ValueKey('backup-passkey-visibility'),
                tooltip: _obscurePasskey ? 'Show passkey' : 'Hide passkey',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: _obscurePasskey ? Icons.visibility : Icons.visibility_off,
                iconSize: sizes.bodyIconSize,
                onPressed: () {
                  setState(() {
                    _obscurePasskey = !_obscurePasskey;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Please enter a passkey";
                }
                if (isBackupPasskeyTooShort(value)) {
                  return "Passkey must be at least $backupPasskeyMinLength characters";
                }
                if (isBackupPasskeyTooLong(value)) {
                  return "Passkey must be at most $backupPasskeyMaxBytes bytes";
                }
                return null;
              },
            ),
            SizedBox(height: sizes.inputSpacing),
            AppTextFormField(
              key: const ValueKey('backup-passkey-confirm-input'),
              controller: _confirmPasskeyController,
              labelText: "Confirm Passkey",
              hintText: "Re-enter passkey",
              isLoading: false,
              filled: true,
              obscureText: _obscureConfirmPasskey,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _onSave(),
              prefixIcon: Icon(Icons.key, size: sizes.bodyIconSize),
              suffixIcon: AppIconButton(
                key: const ValueKey('backup-passkey-confirm-visibility'),
                tooltip: _obscureConfirmPasskey
                    ? 'Show confirm passkey'
                    : 'Hide confirm passkey',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: _obscureConfirmPasskey
                    ? Icons.visibility
                    : Icons.visibility_off,
                iconSize: sizes.bodyIconSize,
                onPressed: () {
                  setState(() {
                    _obscureConfirmPasskey = !_obscureConfirmPasskey;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return "Please confirm your passkey";
                }
                if (value != _passkeyController.text) {
                  return "Passkeys do not match";
                }
                return null;
              },
            ),
            SizedBox(height: sizes.inputSpacing),
            AppSaveButtons(
              isLoading: false,
              onCancel: () => Navigator.of(context).pop(),
              onSave: _onSave,
            ),
          ],
        ),
      ),
    );
  }
}
