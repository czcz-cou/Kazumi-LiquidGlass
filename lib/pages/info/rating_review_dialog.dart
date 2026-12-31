import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/dialog/material_bottom_sheet.dart';
import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/bangumi/bangumi_interest.dart';
import 'package:kazumi/modules/bangumi/bangumi_review.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

Future<bool?> showRatingReviewDialog(
  BuildContext context, {
  required BangumiItem bangumiItem,
  BangumiInterest? interest,
  required Future<bool> Function(BangumiReview review) onSubmit,
}) {
  final size = MediaQuery.sizeOf(context);
  final sheet = size.width < 600 || size.height < 600;
  Widget builder(BuildContext _) => RatingReviewDialog(
        bangumiItem: bangumiItem,
        interest: interest,
        onSubmit: onSubmit,
        sheet: sheet,
      );
  if (!sheet) {
    return KazumiDialog.show<bool>(context: context, builder: builder);
  }
  return showAdaptiveBottomSheet<bool>(
    context: context,
    maxHeightFactor: 0.9,
    // Drag dismissal bypasses PopScope.
    enableDrag: false,
    useRootNavigator: true,
    routeSettings: KazumiDialog.routeSettings,
    builder: builder,
  );
}

class RatingReviewDialog extends StatefulWidget {
  const RatingReviewDialog({
    super.key,
    required this.bangumiItem,
    this.interest,
    required this.onSubmit,
    required this.sheet,
  });

  final BangumiItem bangumiItem;
  final BangumiInterest? interest;
  final Future<bool> Function(BangumiReview review) onSubmit;
  final bool sheet;

  @override
  State<RatingReviewDialog> createState() => _RatingReviewDialogState();
}

class _RatingReviewDialogState extends State<RatingReviewDialog> {
  static const _scoreLabels = [
    '未评分',
    '不忍直视',
    '很差',
    '差',
    '较差',
    '不过不失',
    '还行',
    '推荐',
    '力荐',
    '神作',
    '超神作',
  ];
  static const _maxTags = 10;
  static const _maxTagLength = 10;
  static const _maxCommentLength = 380;

  final _commentController = TextEditingController();
  final _tagController = TextEditingController();
  final _tagFocus = FocusNode();
  final _scrollController = ScrollController();
  late final int _savedScore;
  late final String _initialComment;
  late final Set<String> _initialTags;
  late final List<String> _popularTags;
  late final List<String> _selectedTags;
  late int _score;
  bool _showAllTags = false;
  bool _showCustomTag = false;
  bool _submitting = false;
  bool _confirmingClose = false;
  String? _tagError;
  String? _submitError;

  bool get _textOrTagsChanged =>
      _commentController.text != _initialComment ||
      !setEquals(_selectedTags.toSet(), _initialTags) ||
      _tagController.text.trim().isNotEmpty;

  int get _initialScore => _savedScore > 0 ? _savedScore : 5;

  bool get _editing => _savedScore > 0 || _initialComment.trim().isNotEmpty;

  // The default score is submittable but does not count as an edit.
  bool get _dirty => _score != _initialScore || _textOrTagsChanged;

  bool get _canSubmit =>
      !_submitting && (_score != _savedScore || _textOrTagsChanged);

  bool get _active => mounted && (ModalRoute.of(context)?.isActive ?? false);

  Duration get _duration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  String get _displayName => widget.bangumiItem.nameCn.trim().isNotEmpty
      ? widget.bangumiItem.nameCn.trim()
      : widget.bangumiItem.name;

  @override
  void initState() {
    super.initState();
    final interest = widget.interest;
    _savedScore = (interest?.rate ?? 0).clamp(0, 10);
    _score = _initialScore;
    _initialComment = interest?.comment ?? '';
    _initialTags = (interest?.tags ?? const <String>[]).toSet();
    _selectedTags = _initialTags.toList();
    _popularTags = widget.bangumiItem.tags
        .map((tag) => tag.name.trim())
        .where(
            (tag) => tag.isNotEmpty && tag.characters.length <= _maxTagLength)
        .toSet()
        .toList();
    _commentController.text = _initialComment;
  }

  @override
  void dispose() {
    _commentController.dispose();
    _tagController.dispose();
    _tagFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _setScore(int value) {
    if (_submitting || value == _score) return;
    HapticFeedback.selectionClick();
    setState(() => _score = value);
  }

  void _toggleTag(String tag) {
    if (_submitting) return;
    setState(() {
      if (_selectedTags.remove(tag)) {
        _tagError = null;
      } else if (_selectedTags.length >= _maxTags) {
        _tagError = '最多 $_maxTags 个标签';
      } else {
        _selectedTags.add(tag);
        _tagError = null;
      }
    });
  }

  bool _addCustomTag() {
    if (_submitting) return false;
    final tag = _tagController.text.trim();
    final String? error;
    if (tag.isEmpty) {
      error = '请输入标签';
    } else if (tag.characters.length > _maxTagLength) {
      error = '标签最多 $_maxTagLength 字';
    } else if (_selectedTags.contains(tag)) {
      error = '标签已添加';
    } else if (_selectedTags.length >= _maxTags) {
      error = '最多 $_maxTags 个标签';
    } else {
      error = null;
    }
    setState(() {
      _tagError = error;
      if (error == null) {
        _selectedTags.add(tag);
        _tagController.clear();
      }
    });
    if (error != null) _tagFocus.requestFocus();
    return error == null;
  }

  Future<void> _requestClose() async {
    if (_submitting || _confirmingClose || !_active) return;
    if (!_dirty) {
      KazumiDialog.dismiss(context: context);
      return;
    }
    _confirmingClose = true;
    final discard = await KazumiDialog.show<bool>(
      context: context,
      builder: (dialogContext) => KazumiAlertDialog(
        icon: KazumiIcons.editNoteRounded.resolve(context),
        showIconOnApple: true,
        title: '放弃编辑？',
        message: '未保存的修改将丢失。',
        actions: [
          KazumiAlertAction(
            label: '继续编辑',
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          KazumiAlertAction(
            label: '放弃编辑',
            isDestructive: true,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    _confirmingClose = false;
    if (discard == true && mounted && _active) {
      KazumiDialog.dismiss(context: context);
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit || _confirmingClose) return;
    // Include pending custom input in the submission.
    if (_tagController.text.trim().isNotEmpty && !_addCustomTag()) return;
    if (_commentController.text.characters.length > _maxCommentLength ||
        _selectedTags.length > _maxTags) {
      setState(
          () => _submitError = '吐槽最多 $_maxCommentLength 字，标签最多 $_maxTags 个');
      _revealFeedback();
      return;
    }
    FocusScope.of(context).unfocus();
    final review = BangumiReview(
      score: _score,
      tags: _selectedTags,
      comment: _commentController.text,
    );
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final submitted = await widget.onSubmit(review);
      if (!mounted || !_active) return;
      if (submitted) {
        KazumiDialog.dismiss(context: context, popWith: true);
        return;
      }
    } catch (error, stackTrace) {
      KazumiLogger().e('RatingReviewDialog: failed to submit rating review',
          error: error, stackTrace: stackTrace);
    }
    if (!_active) return;
    setState(() {
      _submitting = false;
      _submitError = '发表失败，请检查网络或 Bangumi 授权';
    });
    _revealFeedback();
  }

  void _revealFeedback() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_duration == Duration.zero) {
        _scrollController.jumpTo(0);
      } else {
        _scrollController.animateTo(0,
            duration: _duration, curve: Curves.easeOutCubic);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardInset = widget.sheet ? media.viewInsets.bottom : 0.0;
    final shortWindow =
        keyboardInset > 0 && media.size.height - keyboardInset < 320;
    final colors = Theme.of(context).colorScheme;
    final horizontalPadding = media.size.width < 360 ? 16.0 : 24.0;
    final content = Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: SizedBox.expand(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!shortWindow)
              widget.sheet ? _buildSheetHeader() : _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                    horizontalPadding, 8, horizontalPadding, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_submitError != null) ...[
                      _buildSubmitError(),
                      const SizedBox(height: 20),
                    ],
                    Text(_displayName,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 20),
                    _buildComment(),
                    const SizedBox(height: 20),
                    _buildScore(),
                    const SizedBox(height: 24),
                    _buildTags(),
                  ],
                ),
              ),
            ),
            _buildActions(),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !_submitting && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestClose();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _requestClose,
          const SingleActivator(LogicalKeyboardKey.enter, control: true):
              _submit,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): _submit,
        },
        child: Focus(
          autofocus: true,
          child: widget.sheet
              ? content
              : Dialog(
                  constraints:
                      const BoxConstraints(maxWidth: 640, maxHeight: 800),
                  insetPadding: const EdgeInsets.all(24),
                  backgroundColor: colors.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28)),
                  clipBehavior: Clip.antiAlias,
                  child: content,
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 24, 12),
        child: Row(children: [
          IconButton(
            tooltip: '关闭',
            onPressed: _submitting ? null : _requestClose,
            icon: Icon(usesAppleDesign(context)
                ? CupertinoIcons.clear
                : KazumiIcons.closeRounded.resolve(context)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_editing ? '编辑吐槽' : '发表吐槽',
                style: Theme.of(context).textTheme.titleLarge),
          ),
        ]),
      );

  Widget _buildSheetHeader() => MaterialBottomSheetHeader(
        title: _editing ? '编辑吐槽' : '发表吐槽',
        trailing: IconButton(
          tooltip: '关闭',
          onPressed: _submitting ? null : _requestClose,
          icon: Icon(usesAppleDesign(context)
              ? CupertinoIcons.clear
              : KazumiIcons.closeRounded.resolve(context)),
        ),
      );

  Widget _buildComment() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (usesAppleDesign(context)) {
      final design = KazumiDesignTokens.of(context);
      final counter = _commentController.text.characters.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CupertinoTextField(
            key: const ValueKey('review-comment'),
            controller: _commentController,
            onChanged: (_) => setState(() {}),
            enabled: !_submitting,
            minLines: 4,
            maxLines: 8,
            maxLength: _maxCommentLength,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.newline,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
            placeholder: '吐槽',
            placeholderStyle: theme.textTheme.bodyLarge?.copyWith(
                  height: 1.6,
                  color: design.tertiaryLabel,
                ),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: design.tertiaryFill,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              '$counter/$_maxCommentLength',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: design.tertiaryLabel),
            ),
          ),
        ],
      );
    }
    return TextField(
      key: const ValueKey('review-comment'),
      controller: _commentController,
      onChanged: (_) => setState(() {}),
      enabled: !_submitting,
      minLines: 4,
      maxLines: 8,
      maxLength: _maxCommentLength,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.newline,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
      decoration: InputDecoration(
        labelText: '吐槽',
        alignLabelWithHint: true,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.all(20),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
      ),
    );
  }

  Widget _buildScore() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Semantics(
            liveRegion: true,
            label: _score == 0 ? '未评分' : '$_score 分，${_scoreLabels[_score]}',
            child: ExcludeSemantics(
              child: AnimatedSwitcher(
                duration: _duration,
                child: SizedBox(
                  key: ValueKey(_score),
                  width: 64,
                  child: Text(_score == 0 ? '—' : '$_score',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSecondaryContainer)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('评分',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: colors.onSecondaryContainer)),
                const SizedBox(height: 4),
                Text(_scoreLabels[_score],
                    style: theme.textTheme.titleMedium
                        ?.copyWith(color: colors.onSecondaryContainer)),
              ])),
          if (_score != 0)
            IconButton(
              tooltip: '清除评分',
              onPressed: _submitting ? null : () => _setScore(0),
              icon: Icon(
                usesAppleDesign(context)
                    ? CupertinoIcons.arrow_counterclockwise
                    : KazumiIcons.restartAltRounded.resolve(context),
                color: colors.onSecondaryContainer,
              ),
            ),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final targetWidth =
              (MediaQuery.textScalerOf(context).scale(16) * 2 + 12)
                  .clamp(48.0, double.infinity);
          final columns = constraints.maxWidth >= targetWidth * 10 + 18
              ? 10
              : constraints.maxWidth >= targetWidth * 5 + 8
                  ? 5
                  : 2;
          return Column(children: [
            for (var start = 1; start <= 10; start += columns) ...[
              if (start > 1) const SizedBox(height: 8),
              ConnectedButtonGroup<int>(
                segments: [
                  for (var value = start; value < start + columns; value++)
                    ButtonSegment(
                      value: value,
                      tooltip: _scoreLabels[value],
                      label: Text(
                        '$value',
                        semanticsLabel: '$value 分',
                      ),
                    ),
                ],
                selected: _score,
                color: colors.surfaceContainerLowest,
                onSelected: _submitting ? null : _setScore,
              ),
            ],
          ]);
        }),
      ]),
    );
  }

  Widget _suggestionChip(String tag, bool apple) {
    final selected = _selectedTags.contains(tag);
    if (!apple) {
      return FilterChip(
        label: Text(tag, overflow: TextOverflow.ellipsis),
        selected: selected,
        showCheckmark: true,
        onSelected: _submitting ? null : (_) => _toggleTag(tag),
      );
    }
    return _AppleTagPill(
      label: tag,
      selected: selected,
      showCheckmark: true,
      onTap: _submitting ? null : () => _toggleTag(tag),
    );
  }

  Widget _buildTags() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final apple = usesAppleDesign(context);
    final design = KazumiDesignTokens.of(context);
    final suggestions = _showAllTags ? _popularTags : _popularTags.take(6);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('标签', style: theme.textTheme.titleMedium)),
        Text('${_selectedTags.length} / $_maxTags',
            style: theme.textTheme.labelLarge
                ?.copyWith(color: colors.onSurfaceVariant)),
      ]),
      const SizedBox(height: 12),
      if (_selectedTags.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final tag in _selectedTags)
            apple
                ? _AppleTagPill(
                    label: tag,
                    selected: true,
                    semanticLabel: '移除标签 $tag',
                    onRemove: _submitting ? null : () => _toggleTag(tag),
                  )
                : InputChip(
                    label: Text(tag, overflow: TextOverflow.ellipsis),
                    selected: true,
                    showCheckmark: false,
                    deleteButtonTooltipMessage: '移除标签 $tag',
                    onDeleted: _submitting ? null : () => _toggleTag(tag),
                  ),
        ]),
        const SizedBox(height: 12),
      ],
      if (_popularTags.isNotEmpty) ...[
        Text('热门标签',
            style: theme.textTheme.labelMedium
                ?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 4),
      ],
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final tag in suggestions) _suggestionChip(tag, apple),
        if (_popularTags.length > 6)
          apple
              ? _AppleTagPill(
                  label: _showAllTags ? '收起' : '更多',
                  icon: _showAllTags
                      ? CupertinoIcons.chevron_up
                      : CupertinoIcons.chevron_down,
                  onTap: _submitting
                      ? null
                      : () => setState(() => _showAllTags = !_showAllTags),
                )
              : ActionChip(
                  avatar: Icon(
                      _showAllTags
                          ? KazumiIcons.expandLessRounded.resolve(context)
                          : KazumiIcons.expandMoreRounded.resolve(context),
                      size: 18),
                  label: Text(_showAllTags ? '收起' : '更多'),
                  onPressed: _submitting
                      ? null
                      : () => setState(() => _showAllTags = !_showAllTags),
                ),
        if (!_showCustomTag)
          apple
              ? _AppleTagPill(
                  label: '自定义标签',
                  icon: CupertinoIcons.plus,
                  onTap: _submitting
                      ? null
                      : () {
                          setState(() => _showCustomTag = true);
                          _tagFocus.requestFocus();
                        },
                )
              : ActionChip(
                  avatar: Icon(KazumiIcons.addRounded.resolve(context), size: 18),
                  label: const Text('自定义标签'),
                  onPressed: _submitting
                      ? null
                      : () {
                          setState(() => _showCustomTag = true);
                          _tagFocus.requestFocus();
                        },
                ),
      ]),
      AnimatedSize(
        duration: _duration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _showCustomTag
            ? Padding(
                padding: const EdgeInsets.only(top: 12),
                child: apple
                    ? CupertinoTextField(
                        key: const ValueKey('review-custom-tag'),
                        controller: _tagController,
                        focusNode: _tagFocus,
                        enabled: !_submitting,
                        maxLength: _maxTagLength,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addCustomTag(),
                        onChanged: (_) => setState(() => _tagError = null),
                        placeholder: '例如：治愈',
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: design.tertiaryFill,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        suffix: IconButton(
                          tooltip: '添加标签',
                          onPressed: _submitting ? null : _addCustomTag,
                          icon: Icon(CupertinoIcons.plus,
                              size: 18, color: colors.primary),
                        ),
                      )
                    : TextField(
                        key: const ValueKey('review-custom-tag'),
                        controller: _tagController,
                        focusNode: _tagFocus,
                        enabled: !_submitting,
                        maxLength: _maxTagLength,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addCustomTag(),
                        onChanged: (_) => setState(() => _tagError = null),
                        decoration: InputDecoration(
                          labelText: '自定义标签',
                          hintText: '例如：治愈',
                          filled: true,
                          fillColor: colors.surfaceContainerLowest,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16)),
                          suffixIcon: IconButton(
                            tooltip: '添加标签',
                            onPressed: _submitting ? null : _addCustomTag,
                            icon: Icon(KazumiIcons.addRounded.resolve(context)),
                          ),
                        ),
                      ),
              )
            : const SizedBox.shrink(),
      ),
      if (_tagError != null)
        Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_tagError!,
                  style:
                      theme.textTheme.bodySmall?.copyWith(color: colors.error)),
            )),
    ]);
  }

  Widget _buildSubmitError() {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(
                usesAppleDesign(context)
                    ? CupertinoIcons.exclamationmark_circle
                    : KazumiIcons.errorOutlineRounded.resolve(context),
                color: colors.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
                child: Text(_submitError!,
                    style: TextStyle(color: colors.onErrorContainer))),
          ]),
        ));
  }

  Widget _buildActions() {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: Row(children: [
        Expanded(
            child: Text('发布至 Bangumi',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant))),
        const SizedBox(width: 16),
        if (_submitting)
          Semantics(
              liveRegion: true,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    LoadingIndicator(
                        size: 24,
                        color: colors.primary,
                        semanticsLabel: '正在发表'),
                    const SizedBox(width: 12),
                    const Text('正在发表…'),
                  ])))
        else
          StateActionButton(
            onPressed: _canSubmit ? _submit : null,
            text: _submitError != null
                ? '重试'
                : _editing
                    ? '保存修改'
                    : '发表',
            icon: _submitError != null
                ? (usesAppleDesign(context)
                    ? CupertinoIcons.arrow_clockwise
                    : KazumiIcons.refreshRounded.resolve(context))
                : (usesAppleDesign(context)
                    ? CupertinoIcons.arrow_up
                    : KazumiIcons.arrowUpwardRounded.resolve(context)),
          ),
      ]),
    );
  }
}

/// iOS-style capsule used for tag selection inside the rating review sheet.
class _AppleTagPill extends StatelessWidget {
  const _AppleTagPill({
    required this.label,
    this.selected = false,
    this.icon,
    this.showCheckmark = false,
    this.onTap,
    this.onRemove,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final IconData? icon;
  final bool showCheckmark;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = KazumiDesignTokens.of(context);
    final colors = Theme.of(context).colorScheme;
    final filled = selected;
    final isAction = icon != null;
    final background = filled
        ? colors.primary
        : (isAction ? tokens.tertiaryFill : tokens.secondaryFill);
    final foreground = filled
        ? colors.onPrimary
        : (isAction ? colors.primary : colors.onSurface);
    final leadingIcon = icon ??
        (showCheckmark && selected ? CupertinoIcons.checkmark : null);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leadingIcon != null) ...[
          Icon(leadingIcon,
              size: 14,
              color: filled ? colors.onPrimary : colors.primary),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (onRemove != null) ...[
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: '移除标签 $label',
            // excludeSemantics drops the GestureDetector action; expose it
            // on the node so VoiceOver can activate the remove button.
            onTap: onRemove,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                child: Icon(CupertinoIcons.xmark_circle_fill,
                    size: 18, color: foreground.withValues(alpha: 0.7)),
              ),
            ),
          ),
        ],
      ],
    );
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: EdgeInsets.fromLTRB(12, 6, onRemove != null ? 8 : 12, 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: content,
    );
    final tappable = onTap != null
        ? IosPressFeedback(onTap: onTap, child: Semantics(label: semanticLabel, button: true, child: pill))
        : Semantics(label: semanticLabel, child: pill);
    return Opacity(opacity: (onTap == null && onRemove == null) ? 0.45 : 1.0, child: tappable);
  }
}
