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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import 'app_icon.dart';

/// Standard application page scaffold.
///
/// Set [scrollable] to `true` for vertically scrolling pages (replaces legacy
/// `ResponsiveScaffold` without nesting duplicate [SafeArea] widgets).
class AppScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final bool? showBackButton;
  final Widget? floatingActionButton;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final bool isEntity;
  final bool scrollable;
  final VoidCallback? onBack;

  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.showBackButton,
    this.floatingActionButton,
    this.actions,
    this.bottomNavigationBar,
    this.isEntity = false,
    this.scrollable = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final barTokens = context.appBarTokens;
    final canGoBack = showBackButton ?? context.canPop();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: barTokens.height,
        automaticallyImplyLeading: false,
        leading: canGoBack
            ? IconButton(
                tooltip: 'Back',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.arrow_back_ios,
                  size: barTokens.backButtonSize,
                ),
                onPressed:
                    onBack ??
                    () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/');
                      }
                    },
              )
            : null,
        title: Row(
          children: [
            AppIcon(size: barTokens.iconSize),
            Flexible(
              child: Text(
                ' ${isEntity ? title.toUpperCase() : title}',
                style: TextStyle(
                  fontSize: barTokens.titleFontSize,
                  fontWeight: isEntity ? FontWeight.w400 : FontWeight.w600,
                  fontFamily: isEntity
                      ? theme.textTheme.bodyLarge?.fontFamily
                      : theme.textTheme.titleLarge?.fontFamily,
                ),
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                maxLines: 1,
              ),
            ),
          ],
        ),
        actions: actions,
      ),
      body: SafeArea(
        child: scrollable ? SingleChildScrollView(child: body) : body,
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
