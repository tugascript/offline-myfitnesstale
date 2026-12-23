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

import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import '../constants/welcome_quotes.dart';
import '../view_models/profile_cubit.dart';
import '../view_models/states/profile_state.dart';

class WelcomeSection extends StatefulWidget {
  final Random? random;

  const WelcomeSection({super.key, this.random});

  @visibleForTesting
  static void resetSessionQuote() => _WelcomeSectionState._sessionQuote = null;

  @override
  State<WelcomeSection> createState() => _WelcomeSectionState();
}

class _WelcomeSectionState extends State<WelcomeSection> {
  static String? _sessionQuote;

  late String _quote;

  String _resolveQuote(Random? random) {
    if (random != null) {
      return pickWelcomeQuote(random);
    }
    return _sessionQuote ??= pickWelcomeQuote();
  }

  @override
  void initState() {
    super.initState();
    _quote = _resolveQuote(widget.random);
  }

  @override
  void didUpdateWidget(covariant WelcomeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.random != widget.random) {
      _quote = _resolveQuote(widget.random);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              return Text(
                "Welcome back ${state.profile?.name ?? "to My Fitness Tale"}!",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: sizes.titleFontSize * 1.15,
                  fontWeight: FontWeight.bold,
                ),
                softWrap: true,
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              );
            },
          ),
          SizedBox(height: sizes.spacing),
          Text(
            _quote,
            key: const ValueKey('home-welcome-quote'),
            textAlign: TextAlign.center,
            softWrap: true,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize * 1.05,
              color: colors.textSubtle,
            ),
          ),
        ],
      ),
    );
  }
}
