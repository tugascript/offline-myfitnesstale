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

import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import 'app_home_navigation_scope.dart';
import 'app_icon.dart';

/// Standard application page scaffold.
///
/// Set [scrollable] to `true` for vertically scrolling pages (replaces legacy
/// `ResponsiveScaffold` without nesting duplicate [SafeArea] widgets).
class AppScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final bool? showBackButton;
  final bool? showHomeButton;
  final bool homeEnabled;
  final Widget? floatingActionButton;
  final List<Widget>? actions;
  final Widget? bottomNavigationBar;
  final bool isEntity;
  final bool scrollable;
  final VoidCallback? onBack;
  final VoidCallback? onHome;

  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.showBackButton,
    this.showHomeButton,
    this.homeEnabled = true,
    this.floatingActionButton,
    this.actions,
    this.bottomNavigationBar,
    this.isEntity = false,
    this.scrollable = false,
    this.onBack,
    this.onHome,
  });

  /// Navigates cleanly back to the root Home route, popping any imperative
  /// pageless routes first and passing a fresh token via `extra` so the Home
  /// shell resets to the Home tab even when `'/'` is already on the stack.
  static void navigateHome(BuildContext context) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final localNavigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    rootNavigator.popUntil((route) => route.isFirst || route.settings is Page);
    if (router != null) {
      router.go('/', extra: Object());
      return;
    }
    localNavigator.popUntil((route) => route.isFirst);
  }

  bool _canPopContext(BuildContext context, GoRouter? router) {
    if (router != null) {
      return router.canPop();
    }
    return Navigator.of(context).canPop();
  }

  bool _isDeepNavigation(BuildContext context, GoRouter? router) {
    final route = ModalRoute.of(context);
    if (route == null || route.isFirst) {
      return false;
    }
    if (AppHomeNavigationScope.maybeOf(context)?.canShowHomeButton
            ?.call(context) ==
        false) {
      return false;
    }
    if (router == null) {
      return false;
    }
    final matches = router.routerDelegate.currentConfiguration.matches;
    final settings = route.settings;
    if (settings is Page) {
      final pageIndex = matches.indexWhere((m) => m.pageKey == settings.key);
      return pageIndex >= 2;
    }
    return matches.length >= 2;
  }

  void _popContext(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/');
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final barTokens = context.appBarTokens;
    final router = (showBackButton == null || showHomeButton == null)
        ? GoRouter.maybeOf(context)
        : null;
    final canGoBack = showBackButton ?? _canPopContext(context, router);
    final canGoHome = showHomeButton ?? _isDeepNavigation(context, router);
    final toolbarHeight = math.max(
      barTokens.height,
      MediaQuery.textScalerOf(context).scale(barTokens.titleFontSize) +
          sizes.padding,
    );
    final resolvedActions = canGoHome
        ? <Widget>[
            IconButton(
              tooltip: 'Go to Home',
              visualDensity: VisualDensity.compact,
              constraints: BoxConstraints(
                minWidth: sizes.minTapTarget,
                minHeight: sizes.minTapTarget,
              ),
              icon: Icon(Icons.home_outlined, size: barTokens.backButtonSize),
              onPressed: homeEnabled
                  ? (onHome ?? () => navigateHome(context))
                  : null,
            ),
            ...?actions,
          ]
        : actions;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: toolbarHeight,
        automaticallyImplyLeading: false,
        leading: canGoBack
            ? IconButton(
                tooltip: 'Back',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.arrow_back_ios,
                  size: barTokens.backButtonSize,
                ),
                onPressed: onBack ?? () => _popContext(context),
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
        actions: resolvedActions,
      ),
      body: SafeArea(
        child: scrollable ? SingleChildScrollView(child: body) : body,
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
