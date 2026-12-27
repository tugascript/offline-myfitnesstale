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

import '../../../../data/repositories/profile/dtos/profile_dto.dart';
import '../../../../data/repositories/profile/dtos/system_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';

class ProfileHeader extends StatelessWidget {
  final ProfileDto profile;
  final SystemDto system;
  final bool isEditing;
  final void Function() editOnPress;

  const ProfileHeader({
    super.key,
    required this.profile,
    required this.system,
    required this.isEditing,
    required this.editOnPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isDarkTheme = theme.brightness == Brightness.dark;
    final grey = colors.textSubtle;

    return AppCard(
      child: Row(
        mainAxisSize: MainAxisSize.max,
        children: [
          _SquareMonogramEmblem(
            initials: _getNameInitials(profile.name),
            size: sizes.thumbnailSize,
            backgroundColor: colors.primary.withValues(
              alpha: isDarkTheme ? 0.2 : 0.1,
            ),
            accentColor: colors.primaryEmphasis,
          ),
          SizedBox(width: sizes.spacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: TextStyle(
                    fontSize: sizes.titleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
                SizedBox(height: sizes.quarterSpacing),
                Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.spacing / 3,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.height,
                          size: sizes.subtitleFontSize,
                          color: grey,
                        ),
                        Flexible(
                          child: Text(
                            " ${system.units == Units.metric ? "${profile.height}cm" : Converters.formatImperialHeight(profile.height)}",
                            style: TextStyle(
                              fontSize: sizes.subtitleFontSize,
                              color: grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _getGenderIcon(profile.gender),
                          size: sizes.subtitleFontSize,
                          color: grey,
                        ),
                        Flexible(
                          child: Text(
                            " ${EnumDisplayNames.getGenderDisplayName(profile.gender)}",
                            style: TextStyle(
                              fontSize: sizes.subtitleFontSize,
                              color: grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!isEditing)
            AppEditIconButton(
              key: const ValueKey('profile-edit'),
              onEdit: editOnPress,
              size: AppIconButtonSize.large,
              tooltip: "Edit Profile",
            ),
        ],
      ),
    );
  }

  IconData _getGenderIcon(Gender? gender) {
    switch (gender) {
      case Gender.male:
        return Icons.male;
      case Gender.female:
        return Icons.female;
      case Gender.other:
        return Icons.transgender;
      case null:
        return Icons.person;
    }
  }

  static final RegExp _whitespaceRe = RegExp(r'\s+');

  String _getNameInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    final names = trimmed.split(_whitespaceRe);

    if (names.length == 1) {
      final graphemes = names[0].characters;
      return graphemes.take(2).toString().toUpperCase();
    }

    final first = names.first.characters.take(1).toString().toUpperCase();
    final last = names.last.characters.take(1).toString().toUpperCase();
    return '$first$last';
  }
}

class _SquareMonogramEmblem extends StatelessWidget {
  final String initials;
  final double size;
  final Color backgroundColor;
  final Color accentColor;

  const _SquareMonogramEmblem({
    required this.initials,
    required this.size,
    required this.backgroundColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Semantics(
      label: 'Profile initials $initials',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _CornerTickPainter(color: accentColor),
          child: Padding(
            padding: EdgeInsets.all(size * 0.055),
            child: Container(
              padding: EdgeInsets.all(sizes.quarterPadding),
              decoration: BoxDecoration(
                color: backgroundColor,
                border: Border.all(color: accentColor, width: size * 0.036),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    initials,
                    style: TextStyle(
                      fontSize: sizes.titleFontSize,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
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

final class _CornerTickPainter extends CustomPainter {
  final Color color;

  const _CornerTickPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final shortest = size.shortestSide;
    final tick = shortest * 0.09;
    final strokeWidth = (shortest * 0.027).clamp(1.0, 3.0);
    final inset = strokeWidth / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..moveTo(inset, inset + tick)
      ..lineTo(inset, inset)
      ..lineTo(inset + tick, inset)
      ..moveTo(size.width - inset - tick, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset - tick);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornerTickPainter oldDelegate) =>
      oldDelegate.color != color;
}
