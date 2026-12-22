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

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';
import 'editor_choice_modal.dart';
import 'editor_draft_session.dart';

enum _DraftReentryChoice { resume, discard, leave }

enum _DraftLeaveChoice { keepAndLeave, continueEditing, discard }

/// Reusable full-screen single-form editor shell backed by [EditorDraftSession].
///
/// Uses the canonical draft envelope required by
/// `EditorDraftRepository.listUnpublishedDrafts`:
/// `{"v": 1, "base": <fingerprint>, "items": {"details": ..., "form": ...}}`.
class DraftFormScaffold extends StatefulWidget {
  final String title;
  final String scope;
  final bool isNew;
  final String baseFingerprint;
  final int formVersion;
  final bool isBusy;
  final bool isDirty;
  final String? errorMessage;
  final String? Function() encodeDraft;
  final bool Function(Map<String, dynamic> formJson) onRestoreDraft;
  final Future<bool> Function() onSave;
  final VoidCallback? onDraftCleared;
  final Widget child;

  const DraftFormScaffold({
    super.key,
    required this.title,
    required this.scope,
    required this.isNew,
    required this.baseFingerprint,
    required this.formVersion,
    required this.isBusy,
    required this.isDirty,
    this.errorMessage,
    required this.encodeDraft,
    required this.onRestoreDraft,
    required this.onSave,
    this.onDraftCleared,
    required this.child,
  });

  @override
  State<DraftFormScaffold> createState() => _DraftFormScaffoldState();
}

class _DraftFormScaffoldState extends State<DraftFormScaffold>
    with WidgetsBindingObserver {
  late final EditorDraftSession _draft = EditorDraftSession(
    scope: widget.scope,
    context: context,
    onStatusChanged: _onDraftStatusChanged,
  );
  bool _allowPop = false;
  bool _isHandlingPop = false;
  bool _isSaving = false;
  bool _isCheckingDraft = true;
  bool _draftRecovered = false;
  bool _draftReadFailed = false;
  bool _pendingCleanup = false;
  bool _pendingReentryDiscardRetry = false;
  String? _draftErrorMessage;
  bool _disposed = false;

  bool get _autosaveBlocked =>
      _isCheckingDraft ||
      _isSaving ||
      _pendingCleanup ||
      _draftReadFailed ||
      _pendingReentryDiscardRetry;

  void _onDraftStatusChanged() {
    if (mounted && !_disposed) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_checkExistingDraft());
      }
    });
  }

  @override
  void didUpdateWidget(covariant DraftFormScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_autosaveBlocked) return;
    if (widget.formVersion != oldWidget.formVersion ||
        widget.isDirty != oldWidget.isDirty) {
      if (widget.isDirty) {
        _draft.scheduleLazy(widget.encodeDraft);
      } else {
        _draft.cancelPending();
        if (_draftRecovered) _draftRecovered = false;
        unawaited(_draft.flush(null, retryOnFailure: false));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (widget.isDirty && !_autosaveBlocked) {
        unawaited(_draft.flushPending());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_draft.dispose());
    super.dispose();
  }

  ({Object? base, Map<String, dynamic> formJson})? _parseDraftEnvelope(
    String raw,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> || decoded['v'] != 1) return null;
      final items = decoded['items'];
      if (items is! Map<String, dynamic>) return null;
      final formJson = items['form'];
      if (formJson is! Map<String, dynamic>) return null;
      return (base: decoded['base'], formJson: formJson);
    } catch (_) {
      return null;
    }
  }

  Future<_DraftReentryChoice?> _promptReentryChoice(bool matchesBase) {
    return showEditorChoiceModal<_DraftReentryChoice>(
      context,
      title: 'Unsaved draft found',
      message: matchesBase
          ? 'Resume your saved changes or discard them?'
          : 'This item changed since your draft was saved.',
      icon: Icons.restore,
      dismissible: false,
      options: matchesBase
          ? const [
              EditorChoiceOption(
                label: 'Resume',
                value: _DraftReentryChoice.resume,
                isPrimary: true,
              ),
              EditorChoiceOption(
                label: 'Discard',
                value: _DraftReentryChoice.discard,
                isDestructive: true,
              ),
            ]
          : const [
              EditorChoiceOption(
                label: 'Discard',
                value: _DraftReentryChoice.discard,
                isDestructive: true,
              ),
              EditorChoiceOption(
                label: 'Leave',
                value: _DraftReentryChoice.leave,
              ),
            ],
    );
  }

  Future<void> _retryDraftRead() async {
    if (_isSaving || _isCheckingDraft) return;
    setState(() {
      _isCheckingDraft = true;
      _draftReadFailed = false;
      _draftErrorMessage = null;
    });
    await _checkExistingDraft();
  }

  Future<void> _retryReentryDiscard() async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _draftErrorMessage = null;
    });
    try {
      final cleared = await _draft.flush(null, retryOnFailure: false);
      if (!mounted || _disposed) return;
      if (!cleared) {
        setState(() {
          _pendingReentryDiscardRetry = true;
          _draftErrorMessage =
              'Could not discard local draft. Please try again.';
        });
        return;
      }
      setState(() {
        _pendingReentryDiscardRetry = false;
        _draftErrorMessage = null;
      });
      widget.onDraftCleared?.call();
    } finally {
      if (mounted && !_disposed) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _retryPostSaveCleanup() async {
    final cleared = await _draft.flush(null, retryOnFailure: false);
    if (!mounted || _disposed) return;
    if (!cleared) {
      setState(() {
        _pendingCleanup = true;
        _draftErrorMessage = 'Saved, but could not clear the local draft. Retry cleanup to continue.';
      });
      return;
    }
    setState(() {
      _pendingCleanup = false;
      _draftErrorMessage = null;
      _allowPop = true;
    });
    widget.onDraftCleared?.call();
  }

  Future<void> _checkExistingDraft() async {
    final result = await _draft.tryRead();
    if (!mounted || _disposed) return;

    if (!result.ok) {
      setState(() {
        _isCheckingDraft = false;
        _draftReadFailed = true;
        _draftErrorMessage = 'Could not load local draft. Autosave is paused so existing draft data is not overwritten.';
      });
      return;
    }

    final raw = result.payload;
    if (raw == null || raw.isEmpty) {
      setState(() => _isCheckingDraft = false);
      return;
    }

    final envelope = _parseDraftEnvelope(raw);
    if (envelope == null) {
      final cleared = await _draft.flush(null, retryOnFailure: false);
      if (!mounted || _disposed) return;
      if (!cleared) {
        setState(() {
          _isCheckingDraft = false;
          _draftReadFailed = true;
          _draftErrorMessage =
              'Could not clear corrupted local draft. Autosave is paused.';
        });
        return;
      }
      setState(() => _isCheckingDraft = false);
      return;
    }

    if (widget.isNew) {
      final restored = widget.onRestoreDraft(envelope.formJson);
      if (!restored) {
        final cleared = await _draft.flush(null, retryOnFailure: false);
        if (!mounted || _disposed) return;
        if (!cleared) {
          setState(() {
            _isCheckingDraft = false;
            _draftReadFailed = true;
            _draftErrorMessage =
                'Could not clear corrupted local draft. Autosave is paused.';
          });
          return;
        }
      }
      if (!mounted || _disposed) return;
      setState(() {
        _isCheckingDraft = false;
        _draftRecovered = restored;
      });
      return;
    }

    final choice = await _promptReentryChoice(
      envelope.base == widget.baseFingerprint,
    );
    if (!mounted || _disposed) return;
    switch (choice) {
      case _DraftReentryChoice.resume:
        final restored = widget.onRestoreDraft(envelope.formJson);
        if (!restored) {
          final cleared = await _draft.flush(null, retryOnFailure: false);
          if (!mounted || _disposed) return;
          if (!cleared) {
            setState(() {
              _isCheckingDraft = false;
              _draftReadFailed = true;
              _draftErrorMessage =
                  'Could not clear corrupted local draft. Autosave is paused.';
            });
            return;
          }
        }
        setState(() {
          _isCheckingDraft = false;
          _draftRecovered = restored;
        });
      case _DraftReentryChoice.discard:
        final cleared = await _draft.flush(null, retryOnFailure: false);
        if (!mounted || _disposed) return;
        if (!cleared) {
          setState(() {
            _isCheckingDraft = false;
            _pendingReentryDiscardRetry = true;
            _draftErrorMessage =
                'Could not discard local draft. Please try again.';
          });
          return;
        }
        widget.onDraftCleared?.call();
        setState(() => _isCheckingDraft = false);
      case _DraftReentryChoice.leave:
      case null:
        setState(() {
          _isCheckingDraft = false;
          _allowPop = true;
        });
        if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving || widget.isBusy) return;
    setState(() => _isSaving = true);
    try {
      if (_pendingCleanup) {
        await _retryPostSaveCleanup();
        return;
      }
      final saved = await widget.onSave();
      if (!mounted || _disposed) return;
      if (saved) {
        _draft.cancelPending();
        final cleared = await _draft.flush(null, retryOnFailure: false);
        if (!mounted || _disposed) return;
        if (!cleared) {
          setState(() {
            _pendingCleanup = true;
            _draftErrorMessage = 'Saved, but could not clear the local draft. Retry cleanup to continue.';
          });
          return;
        }
        setState(() {
          _draftErrorMessage = null;
          _allowPop = true;
        });
        widget.onDraftCleared?.call();
      }
    } finally {
      if (mounted && !_disposed) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handlePopAttempt() async {
    if (_isHandlingPop || _isSaving || widget.isBusy) return;
    if (_pendingCleanup) {
      setState(() {
        _draftErrorMessage ??= 'Saved, but could not clear the local draft. Retry cleanup to continue.';
      });
      return;
    }
    if (!widget.isDirty) {
      setState(() => _allowPop = true);
      if (mounted) Navigator.of(context).maybePop();
      return;
    }

    _isHandlingPop = true;
    try {
      final choice = await showEditorChoiceModal<_DraftLeaveChoice>(
        context,
        title: 'Unsaved changes',
        message: 'Save your draft locally to continue later, or discard it?',
        icon: Icons.edit_note,
        dismissible: true,
        options: const [
          EditorChoiceOption(
            label: 'Keep draft and leave',
            value: _DraftLeaveChoice.keepAndLeave,
            isPrimary: true,
          ),
          EditorChoiceOption(
            label: 'Continue editing',
            value: _DraftLeaveChoice.continueEditing,
          ),
          EditorChoiceOption(
            label: 'Discard',
            value: _DraftLeaveChoice.discard,
            isDestructive: true,
          ),
        ],
      );
      if (!mounted || _disposed) return;
      switch (choice) {
        case _DraftLeaveChoice.keepAndLeave:
          final flushed = await _draft.flush(widget.encodeDraft());
          if (!mounted || _disposed) return;
          if (!flushed) {
            setState(() {});
            return;
          }
          setState(() => _allowPop = true);
          Navigator.of(context).pop();
        case _DraftLeaveChoice.discard:
          _draft.cancelPending();
          final cleared = await _draft.flush(null, retryOnFailure: false);
          if (!mounted || _disposed) return;
          if (!cleared) {
            setState(() {
              _draftErrorMessage =
                  'Could not discard local draft. Please try again.';
            });
            return;
          }
          setState(() {
            _draftErrorMessage = null;
            _allowPop = true;
          });
          widget.onDraftCleared?.call();
          Navigator.of(context).pop();
        case _DraftLeaveChoice.continueEditing:
        case null:
          break;
      }
    } finally {
      _isHandlingPop = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isBusy = widget.isBusy || _isSaving;
    final showDirtyCue =
        widget.isDirty || _draft.hasWriteFailure || _draftRecovered;

    return PopScope(
      canPop: _allowPop || (!_pendingCleanup && !widget.isDirty && !isBusy),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_handlePopAttempt());
      },
      child: AppScaffold(
        title: widget.title,
        showBackButton: true,
        scrollable: true,
        onBack: () {
          if (!_pendingCleanup && !widget.isDirty && !isBusy) {
            setState(() => _allowPop = true);
            Navigator.of(context).pop();
            return;
          }
          unawaited(_handlePopAttempt());
        },
        actions: [
          Padding(
            padding: EdgeInsets.only(right: sizes.halfPadding),
            child: _pendingCleanup
                ? AppElevatedButton(
                    key: const ValueKey('draft-form-save'),
                    label: 'Retry cleanup',
                    isDense: true,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _handleSave,
                  )
                : (widget.isDirty || widget.isNew)
                ? AppElevatedButton(
                    key: const ValueKey('draft-form-save'),
                    label: 'Save',
                    isDense: true,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _handleSave,
                  )
                : AppTextButton(
                    key: const ValueKey('draft-form-save'),
                    label: 'Save',
                    isDense: true,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _handleSave,
                  ),
          ),
        ],
        body: Padding(
          padding: EdgeInsets.all(sizes.viewPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDirtyCue && !_pendingCleanup) ...[
                _DraftStatusCue(
                  hasWriteFailure: _draft.hasWriteFailure,
                  isWriting: _draft.isWriting,
                  isDirty: widget.isDirty,
                ),
                SizedBox(height: sizes.spacing),
              ],
              if (_draftErrorMessage case final draftErr?) ...[
                AppCallout(
                  key: const ValueKey('draft-form-draft-error'),
                  tone: AppCalloutTone.danger,
                  icon: Icons.error_outline,
                  message: draftErr,
                ),
                if (_draftReadFailed) ...[
                  SizedBox(height: sizes.halfSpacing),
                  AppTextButton(
                    key: const ValueKey('draft-form-retry-read'),
                    label: 'Retry Draft Load',
                    icon: Icons.refresh,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _retryDraftRead,
                  ),
                ] else if (_pendingReentryDiscardRetry) ...[
                  SizedBox(height: sizes.halfSpacing),
                  AppTextButton(
                    key: const ValueKey('draft-form-retry-discard'),
                    label: 'Retry Discard',
                    icon: Icons.delete_outline,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _retryReentryDiscard,
                  ),
                ],
                SizedBox(height: sizes.spacing),
              ],
              if (widget.errorMessage case final errorMessage?) ...[
                AppCallout(
                  tone: AppCalloutTone.danger,
                  icon: Icons.error_outline,
                  message: errorMessage,
                ),
                SizedBox(height: sizes.spacing),
              ],
              if (_isCheckingDraft)
                AppSkeleton.detailPlaceholder()
              else if (_pendingCleanup)
                AppElevatedButton(
                  key: const ValueKey('draft-form-retry-cleanup'),
                  label: 'Retry Cleanup',
                  icon: Icons.refresh,
                  isLoading: isBusy,
                  onPressed: isBusy ? null : _handleSave,
                )
              else
                widget.child,
              SizedBox(height: sizes.doubleSpacing),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftStatusCue extends StatelessWidget {
  final bool hasWriteFailure;
  final bool isWriting;
  final bool isDirty;

  const _DraftStatusCue({
    required this.hasWriteFailure,
    required this.isWriting,
    required this.isDirty,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final String label;
    final IconData icon;
    final Color color;

    if (hasWriteFailure) {
      label = 'Could not save draft locally';
      icon = Icons.error_outline;
      color = colors.danger;
    } else if (isWriting) {
      label = 'Unsaved changes · Saving draft...';
      icon = Icons.sync;
      color = colors.primaryEmphasis;
    } else if (isDirty) {
      label = 'Unsaved changes · Draft saved locally';
      icon = Icons.cloud_done_outlined;
      color = colors.primaryEmphasis;
    } else {
      label = 'Draft restored';
      icon = Icons.restore;
      color = colors.info;
    }

    return Row(
      key: const ValueKey('draft-form-dirty-cue'),
      children: [
        Icon(icon, size: sizes.iconXs, color: color),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
