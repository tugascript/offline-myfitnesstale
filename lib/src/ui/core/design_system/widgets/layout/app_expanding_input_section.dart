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
import '../inputs/app_text_form_field.dart';

class AppExpandingInputSection extends StatefulWidget {
  final bool isLoading;
  final bool initiallyExpanded;
  final String title;
  final String labelText;
  final Widget? prefixIcon;
  final List<Widget> children;

  const AppExpandingInputSection({
    super.key,
    this.isLoading = false,
    this.initiallyExpanded = false,
    required this.title,
    required this.labelText,
    this.prefixIcon,
    required this.children,
  });

  @override
  State<AppExpandingInputSection> createState() =>
      _AppExpandingInputSectionState();
}

class _AppExpandingInputSectionState extends State<AppExpandingInputSection> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          child: IgnorePointer(
            child: AppTextFormField(
              key: ValueKey(widget.title),
              filled: true,
              labelText: widget.labelText,
              prefixIcon: widget.prefixIcon,
              isLoading: widget.isLoading,
              initialValue: widget.title,
              readOnly: true,
              enabled: true,
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: sizes.halfSpacing),
                child: Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: _isExpanded
                      ? theme.colorScheme.secondary
                      : theme.colorScheme.onSurface,
                  size: sizes.fontSize * 1.5,
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.fastOutSlowIn,
          alignment: Alignment.topCenter,
          child: AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
            crossFadeState: _isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
          ),
        ),
      ],
    );
  }
}
