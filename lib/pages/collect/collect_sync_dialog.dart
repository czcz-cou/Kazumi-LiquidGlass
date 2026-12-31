import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/ios_controls.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/modules/bangumi/sync_priority.dart';
import 'package:kazumi/modules/collect/collect_sync_plan.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

enum CollectSyncStep {
  webDav('WebDAV 收藏', '合并本地与云端收藏', Icons.cloud_sync_rounded),
  bangumi('Bangumi 状态', '同步追番状态', Icons.bookmarks_rounded),
  upload('回传 WebDAV', '上传合并后的收藏', Icons.cloud_upload_rounded);

  const CollectSyncStep(this._title, this._description, this._icon);

  final String _title;
  final String _description;
  final IconData _icon;
}

typedef CollectSyncOperation = Future<bool> Function(
  CollectSyncStep step, {
  required ValueChanged<String> onError,
  required void Function(String message, int current, int total) onProgress,
});

enum _StepStatus { waiting, running, succeeded, failed, skipped }

enum _SyncPhase { ready, running, finished }

class _StepState {
  _StepState(this.step);

  final CollectSyncStep step;
  _StepStatus status = _StepStatus.waiting;
  String? message;
  double? progress;
}

class CollectSyncDialog extends StatefulWidget {
  const CollectSyncDialog({
    super.key,
    required this.plan,
    required this.priority,
    required this.onSync,
  });

  final CollectSyncPlan plan;
  final BangumiSyncPriority priority;
  final CollectSyncOperation onSync;

  @override
  State<CollectSyncDialog> createState() => _CollectSyncDialogState();
}

class _CollectSyncDialogState extends State<CollectSyncDialog> {
  late List<_StepState> _steps = _createSteps();
  _SyncPhase _phase = _SyncPhase.ready;

  bool get _running => _phase == _SyncPhase.running;
  bool get _finished => _phase == _SyncPhase.finished;

  List<_StepState> _createSteps() => [
        if (widget.plan.shouldSyncWebDavCollectibles)
          _StepState(CollectSyncStep.webDav),
        if (widget.plan.shouldSyncBangumi) _StepState(CollectSyncStep.bangumi),
        if (widget.plan.shouldSyncWebDavCollectibles &&
            widget.plan.shouldSyncBangumi)
          _StepState(CollectSyncStep.upload),
      ];

  // Removed routes can stay mounted until their exit animation ends.
  bool get _active => mounted && (ModalRoute.of(context)?.isActive ?? false);
  bool get _hasFailure =>
      _steps.any((step) => step.status == _StepStatus.failed);
  bool get _hasSuccess =>
      _steps.any((step) => step.status == _StepStatus.succeeded);

  Future<void> _start() async {
    if (_running || !widget.plan.canSync) return;
    setState(() {
      _steps = _createSteps();
      _phase = _SyncPhase.running;
    });
    for (final state in _steps) {
      if (!_active) return;
      if (state.step == CollectSyncStep.upload &&
          !widget.plan.shouldUploadWebDavAfterBangumi(
            webDavSynced: _steps.any((s) =>
                s.step == CollectSyncStep.webDav &&
                s.status == _StepStatus.succeeded),
            bangumiSynced: _steps.any((s) =>
                s.step == CollectSyncStep.bangumi &&
                s.status == _StepStatus.succeeded),
          )) {
        setState(() {
          state.status = _StepStatus.skipped;
          state.message = '前两步未全部完成';
        });
        continue;
      }
      setState(() {
        state.status = _StepStatus.running;
        state.message = '正在连接…';
      });
      bool succeeded = false;
      String? failure;
      try {
        succeeded = await widget.onSync(
          state.step,
          onError: (message) => failure = message,
          onProgress: (message, current, total) {
            if (!_active || state.status != _StepStatus.running) return;
            setState(() {
              state.message =
                  total > 0 ? '$message · $current / $total' : message;
              state.progress = total > 0
                  ? (current / total).clamp(0.0, 1.0).toDouble()
                  : null;
            });
          },
        );
      } catch (_) {
        failure ??= '连接中断，请检查网络或设置';
      }
      if (!_active) return;
      setState(() {
        state.status = succeeded ? _StepStatus.succeeded : _StepStatus.failed;
        state.message = succeeded ? null : failure ?? '请检查网络或同步设置';
        state.progress = null;
      });
    }
    if (!_active) return;
    setState(() => _phase = _SyncPhase.finished);
  }

  void _openSettings() => Navigator.of(context).pop(true);

  String get _title {
    if (!widget.plan.canSync) return '开启收藏同步';
    if (_running) return '正在同步收藏';
    if (!_finished) return '同步收藏';
    if (!_hasFailure) return '收藏已同步';
    return _hasSuccess ? '部分同步完成' : '同步未完成';
  }

  String? get _description {
    if (!widget.plan.canSync) return null;
    if (_running) {
      final current = _steps.indexWhere((s) => s.status == _StepStatus.running);
      return '第 ${current + 1} / ${_steps.length} 步 · 请保持应用开启';
    }
    if (!_finished) return '同步全部收藏分类';
    if (_hasFailure && _hasSuccess) return '已完成的更改已保留';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final failed = _finished && _hasFailure;
    final description = _description;
    final closeLabel =
        widget.plan.canSync && !_finished ? '取消' : '关闭';
    final primaryLabel = _finished
        ? (failed ? '重新同步' : '完成')
        : '开始同步';

    final actions = _running
        ? const <KazumiAlertAction>[]
        : [
            if (!_finished || failed)
              KazumiAlertAction(
                label: closeLabel,
                onPressed: () => Navigator.of(context).pop(),
              ),
            if (widget.plan.canSync)
              KazumiAlertAction(
                label: primaryLabel,
                isDefault: true,
                onPressed: _finished && !failed
                    ? () => Navigator.of(context).pop()
                    : _start,
              ),
          ];

    final badge = AnimatedSwitcher(
      duration: duration,
      child: _running
          ? LoadingIndicator(
              key: const ValueKey('syncing'),
              size: 64,
              color: colors.primary,
              semanticsLabel: '正在同步收藏',
            )
          : StateIconBadge(
              key: ValueKey((_finished, failed)),
              icon: failed
                  ? KazumiIcons.syncProblemRounded.resolve(context)
                  : _finished
                      ? KazumiIcons.doneAllRounded.resolve(context)
                      : KazumiIcons.syncRounded.resolve(context),
              size: 64,
              iconSize: 32,
              backgroundColor: failed
                  ? colors.errorContainer
                  : colors.primaryContainer,
              foregroundColor: failed
                  ? colors.onErrorContainer
                  : colors.onPrimaryContainer,
            ),
    );

    final rows = [
      if (!widget.plan.canSync) ...[
        _setupRow('WebDAV', '设置服务器，开启收藏同步',
            KazumiIcons.cloudSyncRounded.resolve(context),
            first: true),
        const SizedBox(height: splitListRowGap),
        _setupRow('Bangumi', '连接账号，开启状态同步',
            KazumiIcons.bookmarksRounded.resolve(context),
            last: true),
      ] else ...[
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0) const SizedBox(height: splitListRowGap),
          _stepRow(_steps[i], i),
        ],
        if (_phase == _SyncPhase.ready && widget.plan.shouldSyncBangumi) ...[
          const SizedBox(height: 16),
          Text(
            '冲突处理：${widget.priority.label}',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    ];

    return PopScope(
      canPop: !_running,
      child: usesAppleDesign(context)
          ? KazumiAlertDialog(
              message: description,
              content: SizedBox(
                width: 392,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: badge),
                    const SizedBox(height: 24),
                    ...rows,
                  ],
                ),
              ),
              title: _title,
              actions: actions,
            )
          : AlertDialog(
              backgroundColor: colors.surfaceContainerHigh,
              iconPadding: const EdgeInsets.only(top: 24),
              icon: badge,
              title: Text(
                _title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              content: SizedBox(
                width: 392,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (description != null) ...[
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 20),
                    ],
                    ...rows,
                  ],
                ),
              ),
              actions: kazumiMaterialAlertActions(context, actions),
            ),
    );
  }

  Widget _setupRow(
    String title,
    String description,
    IconData icon, {
    bool first = false,
    bool last = false,
  }) {
    final theme = Theme.of(context);
    final colors = Theme.of(context).colorScheme;
    if (usesAppleDesign(context)) {
      return SplitListRow(
        first: first,
        last: last,
        onTap: _openSettings,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(icon, color: colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_right, size: 20),
            ],
          ),
        ),
      );
    }
    return SplitListRow(
      first: first,
      last: last,
      onTap: _openSettings,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, color: colors.primary),
        title: Text(title, style: theme.textTheme.titleSmall),
        subtitle: Text(description),
        trailing: Icon(
          KazumiIcons.chevronRightRounded.resolve(context),
        ),
      ),
    );
  }

  Widget _stepRow(_StepState state, int index) {
    final theme = Theme.of(context);
    final colors = Theme.of(context).colorScheme;
    final apple = usesAppleDesign(context);
    final active = state.status == _StepStatus.running;
    final failed = state.status == _StepStatus.failed;
    final detail = state.status == _StepStatus.waiting
        ? (_running ? null : state.step._description)
        : state.message;
    final foreground = failed
        ? colors.onErrorContainer
        : active
            ? colors.onSecondaryContainer
            : colors.onSurface;
    final statusLabel = switch (state.status) {
      _StepStatus.waiting => _running ? '等待中' : '第 ${index + 1} 步',
      _StepStatus.running => '同步中',
      _StepStatus.succeeded => '已完成',
      _StepStatus.failed => '未完成',
      _StepStatus.skipped => '已跳过',
    };
    final stepIcon = apple
        ? switch (state.step) {
            CollectSyncStep.webDav => CupertinoIcons.cloud,
            CollectSyncStep.bangumi => CupertinoIcons.bookmark,
            CollectSyncStep.upload => CupertinoIcons.cloud_upload,
          }
        : state.step._icon;
    final icon = switch (state.status) {
      _StepStatus.succeeded =>
        apple ? CupertinoIcons.checkmark_circle_fill : Icons.check_circle_rounded,
      _StepStatus.failed =>
        apple ? CupertinoIcons.exclamationmark_circle : Icons.error_outline_rounded,
      _StepStatus.skipped =>
        apple ? CupertinoIcons.minus_circle : Icons.remove_circle_outline_rounded,
      _ => stepIcon,
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: failed
            ? colors.errorContainer
            : active
                ? colors.secondaryContainer
                : colors.surfaceContainerLow,
        borderRadius: splitListRowRadius(
          first: index == 0,
          last: index == _steps.length - 1,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 24, color: foreground),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(state.step._title,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(color: foreground)),
                        Text(statusLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                                color: active || failed
                                    ? foreground
                                    : colors.onSurfaceVariant)),
                      ],
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: active || failed
                              ? foreground
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (failed && _finished) ...[
                      const SizedBox(height: 4),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onErrorContainer,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: _openSettings,
                        icon: Icon(
                          apple ? CupertinoIcons.gear : Icons.settings_rounded,
                          size: 18,
                        ),
                        label: const Text('检查设置'),
                      ),
                    ],
                    if (active && state.progress != null) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: state.progress,
                        color: colors.primary,
                        backgroundColor:
                            colors.onSecondaryContainer.withValues(alpha: 0.12),
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(4),
                        trackGap: 4,
                        semanticsLabel: state.step._title,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
