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
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/themes/colors.dart';
import '../../../core/widgets/editors/save_buttons.dart';
import '../../../core/widgets/layout/app_modal.dart';
import '../../../core/widgets/layout/app_text_form_field.dart';

class ImportPasswordModal extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final String fileName;
  final String? errorMessage;

  const ImportPasswordModal({
    super.key,
    required this.sizes,
    required this.fileName,
    this.errorMessage,
  });

  @override
  State<ImportPasswordModal> createState() => _ImportPasswordModalState();
}

class _ImportPasswordModalState extends State<ImportPasswordModal> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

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
    final theme = Theme.of(context);
    final descriptionColor = ThemedColors.themedGrey.fromBrightness(
      theme.brightness,
    );

    return AppModal(
      sizes: widget.sizes,
      title: 'Unlock Backup',
      icon: Icons.lock_open_outlined,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.sizes.modalMaxWidth),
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
                  fontSize: widget.sizes.smallFontSize,
                  color: descriptionColor,
                ),
              ),
              if (widget.errorMessage != null) ...[
                SizedBox(height: widget.sizes.halfSpacing),
                Text(
                  widget.errorMessage!,
                  key: const ValueKey('import-password-error'),
                  style: TextStyle(
                    fontSize: widget.sizes.smallFontSize,
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              SizedBox(height: widget.sizes.inputSpacing),
              AppTextFormField(
                key: const ValueKey('import-password-input'),
                controller: _passwordController,
                labelText: 'Backup Password',
                hintText: 'Enter password',
                fontSize: widget.sizes.fontSize,
                padding: widget.sizes.padding,
                isLoading: false,
                filled: true,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _onSubmit(),
                prefixIcon: Icon(Icons.key, size: widget.sizes.iconFontSize),
                suffixIcon: IconButton(
                  key: const ValueKey('import-password-visibility'),
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                    size: widget.sizes.iconFontSize,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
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
              SizedBox(height: widget.sizes.inputSpacing),
              SaveButtons(
                sizes: widget.sizes,
                isLoading: false,
                onCancel: () => Navigator.of(context).pop(),
                onSave: _onSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
