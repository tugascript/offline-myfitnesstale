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

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/view_models/editor_draft_cubit.dart';

class EditorWorkspace extends StatefulWidget {
  final String scope, title, addLabel;
  final Widget header, child;
  final List<Map<String, Object?>> items;
  final ValueChanged<List<Map<String, dynamic>>> restore;
  final VoidCallback? add;
  final Future<bool> Function() save;
  final bool busy, editingHeader;
  final Map<String, Object?>? metadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final Future<bool> Function()? saveMetadata;
  final String revision;
  const EditorWorkspace({
    super.key,
    this.metadata,
    this.restoreMetadata,
    this.saveMetadata,
    this.revision = "",
    required this.scope,
    required this.title,
    required this.header,
    required this.child,
    required this.items,
    required this.restore,
    required this.add,
    required this.addLabel,
    required this.save,
    required this.busy,
    this.editingHeader = false,
  });
  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();
}

class _EditorWorkspaceState extends State<EditorWorkspace>
    with WidgetsBindingObserver {
  late final _draft = EditorDraftCubit(widget.scope);
  late String _base;
  late String _initialItems;
  late String _current;
  bool _ready = false, _closing = false, _saving = false;
  bool get _dirty => _base != _current;
  String? get _payload => _dirty
      ? jsonEncode({'base': _base, 'items': jsonDecode(_current)})
      : null;
  @override
  void initState() {
    super.initState();
    _initialItems = jsonEncode(widget.items);
    _base = _current = _encode();
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  String _encode() => jsonEncode({
    'revision': widget.revision,
    'details': widget.metadata,
    'rows': widget.items,
  });
  Future<void> _resume() async {
    final raw = await _draft.read();
    if (!mounted) return;

    if (raw != null) {
      try {
        final record = jsonDecode(raw) as Map<String, dynamic>;
        final matches = record['base'] == _base;
        final answer = await _choices(
          matches
              ? 'Resume unfinished changes?'
              : 'The saved version changed. Discard outdated draft?',
          matches ? ['Resume', 'Discard'] : ['Discard', 'Leave'],
        );
        if (!mounted) return;
        if (answer == 'Resume') {
          final data = record['items'] as Map<String, dynamic>;
          widget.restore((data['rows'] as List).cast<Map<String, dynamic>>());
          if (data['details'] != null) {
            widget.restoreMetadata?.call(
              data['details'] as Map<String, dynamic>,
            );
          }
        } else if (answer == 'Discard') {
          await _draft.flush(null);
        } else {
          if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          return;
        }
      } catch (_) {
        if (mounted) AppSnackBar.showError(context, 'Unable to restore draft.');
      }
    }
    if (mounted) setState(() => _ready = true);
  }

  Future<String?> _choices(String title, List<String> labels) =>
      showAppBottomSheet<String>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        builder: (ctx) => AppBottomSheet(
          showCloseButton: false,
          child: SingleChildScrollView(
            child: Column(
              children: [
                Text(title),
                for (final label in labels)
                  AppTextButton(
                    label: label,
                    onPressed: () => Navigator.of(ctx).pop(label),
                  ),
              ],
            ),
          ),
        ),
      );
  @override
  void didUpdateWidget(EditorWorkspace old) {
    super.didUpdateWidget(old);
    if (!_ready || _closing || _saving) return;
    final next = _encode();
    if (next != _current) {
      _current = next;
      _draft.schedule(_payload);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _dirty && !_closing && _ready) {
      _draft.flush(_payload);
    }
  }

  Future<void> _leave() async {
    if (_closing || _saving || widget.busy || !_ready) return;
    if (_dirty) {
      final choice = await _choices('Leave editor?', [
        'Keep draft and leave',
        'Continue editing',
        'Discard',
      ]);
      if (!mounted || choice == null || choice == 'Continue editing') return;
      if (!await _draft.flush(choice == 'Discard' ? null : _payload)) {
        if (mounted) AppSnackBar.showError(context, 'Could not update draft.');
        return;
      }
    }
    if (mounted) {
      _closing = true;
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    if (_saving || widget.busy) return;
    setState(() => _saving = true);
    try {
      if (_dirty || widget.items.isEmpty) {
        final save =
            jsonEncode(widget.items) == _initialItems &&
                widget.metadata != null &&
                widget.saveMetadata != null
            ? widget.saveMetadata!
            : widget.save;
        if (!await save()) {
          if (mounted && _dirty) {
            await _draft.flush(_payload);
          }
          return;
        }
      }
      _closing = true;
      final cleared = await _draft.flush(null);
      if (mounted && !cleared) {
        AppSnackBar.showError(
          context,
          'Saved, but the recovery draft could not be removed.',
        );
      }
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        if (mounted) {
          _initialItems = jsonEncode(widget.items);
          _base = _current = _encode();
        }
        _closing = false;
      }
    } finally {
      if (mounted && !_closing) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draft.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.busy || _saving || !_ready;
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: AppScaffold(
        title: widget.title,
        onBack: _leave,
        showBackButton: true,
        scrollable: true,
        isEntity: true,
        actions: [
          AppTextButton(
            label: 'Save',
            onPressed: disabled || widget.editingHeader ? null : _save,
          ),
        ],
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(context.appSizes.padding),
            child: AppElevatedButton(
              label: widget.addLabel,
              onPressed: disabled || widget.editingHeader ? null : widget.add,
            ),
          ),
        ),
        body: Padding(
          padding: EdgeInsets.all(context.appSizes.viewPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AbsorbPointer(absorbing: disabled, child: widget.header),
              SizedBox(height: context.appSizes.spacing),
              if (_ready)
                AbsorbPointer(absorbing: disabled, child: widget.child)
              else
                AppSkeleton.detailPlaceholder(),
            ],
          ),
        ),
      ),
    );
  }
}
