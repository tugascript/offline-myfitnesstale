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

import '../../../../data/services/diagnostics/local_crash_log_service.dart';
import '../../../core/design_system/design_system.dart';

/// Compact About & Legal section displaying app version, GPLv3 notice,
/// an offline privacy summary modal, and Flutter's open-source license page.
class AboutSection extends StatelessWidget {
  static const String sourceRepositoryUrl =
      'https://github.com/tugascript/offline-myfitnesstale';

  static const List<({String title, String body})> _privacyPoints = [
    (
      title: 'On-device storage',
      body:
          'All workouts, nutrition, weight, and profile data stays in a '
          'local SQLite database (app.db).',
    ),
    (
      title: 'Zero telemetry',
      body:
          'No account required, no analytics SDKs, no ad trackers, and '
          'no third-party crash reporting.',
    ),
    (
      title: 'Optional backups & video',
      body:
          'Cloud or local-folder backups only run if you enable them. '
          'Encrypted backups use Argon2id and XChaCha20-Poly1305 '
          'before leaving your device. Playing exercise videos '
          'streams directly from YouTube.',
    ),
    (
      title: 'Local crash logs',
      body:
          'Uncaught errors are sanitized and saved locally under '
          'Settings → Diagnostics. They are never uploaded automatically.',
    ),
    (
      title: 'Export & deletion',
      body:
          'Export a copy of your data anytime under Settings → Data '
          'Export. Uninstalling or clearing app storage permanently '
          'deletes your local data.',
    ),
  ];

  const AboutSection({super.key});

  Future<void> _showPrivacyModal(BuildContext context) {
    return showAppModal<void>(
      context: context,
      builder: (modalContext) {
        final sizes = modalContext.appSizes;
        final colors = modalContext.appColors;
        final titleStyle = TextStyle(
          fontSize: sizes.smallFontSize,
          fontWeight: FontWeight.bold,
          color: colors.textPrimary,
        );
        final bodyStyle = TextStyle(
          fontSize: sizes.smallFontSize,
          color: colors.textSubtle,
        );

        return AppModal(
          title: 'Privacy & Data',
          icon: Icons.shield_outlined,
          closeButtonKey: const ValueKey('about-privacy-close'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: sizes.halfSpacing,
            children: [
              for (final point in _privacyPoints)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: sizes.quarterSpacing,
                  children: [
                    Text(point.title, style: titleStyle),
                    Text(point.body, style: bodyStyle),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  void _openLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: 'My Fitness Tale',
      applicationVersion: LocalCrashLogService.appVersion,
      applicationLegalese:
          '© 2026 Afonso Barracha · GNU GPL v3.0 (with App Store exception)\n'
          'Source: $sourceRepositoryUrl',
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final metaStyle = TextStyle(
      fontSize: sizes.smallFontSize,
      color: colors.textSubtle,
    );

    return Column(
      key: const ValueKey('profile-about-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.info_outline, size: sizes.subtitleIconSize),
            SizedBox(width: sizes.quarterSpacing),
            Flexible(
              child: Text(
                'About',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.quarterSpacing),
        Text(
          'My Fitness Tale v${LocalCrashLogService.appVersion} (Beta)\n'
          'GNU GPL v3.0 · Local-first · Zero telemetry',
          style: metaStyle,
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: sizes.minTapTarget),
          child: SelectableText(
            'Source: $sourceRepositoryUrl',
            style: metaStyle,
          ),
        ),
        SizedBox(height: sizes.halfSpacing),
        AppButtonRow(
          children: [
            AppTextButton(
              key: const ValueKey('about-privacy-button'),
              onPressed: () => _showPrivacyModal(context),
              uppercase: false,
              icon: Icons.shield_outlined,
              label: 'Privacy',
            ),
            AppTextButton(
              key: const ValueKey('about-licenses-button'),
              onPressed: () => _openLicenses(context),
              uppercase: false,
              icon: Icons.description_outlined,
              label: 'Open-source licenses',
            ),
          ],
        ),
      ],
    );
  }
}
