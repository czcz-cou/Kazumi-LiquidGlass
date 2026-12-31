import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:scrollview_observer/scrollview_observer.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/dialog/material_bottom_sheet.dart';
import 'package:kazumi/modules/download/download_module.dart';
import 'package:kazumi/modules/roads/road_module.dart';
import 'package:kazumi/pages/download/download_controller.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/episode_url.dart';
import 'package:kazumi/utils/haptics.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class DownloadEpisodeSheet extends StatefulWidget {
  final int road;
  final VideoPageController videoPageController;

  const DownloadEpisodeSheet({
    super.key,
    required this.road,
    required this.videoPageController,
  });

  @override
  State<DownloadEpisodeSheet> createState() => _DownloadEpisodeSheetState();
}

class _DownloadEpisodeSheetState extends State<DownloadEpisodeSheet> {
  VideoPageController get videoPageController => widget.videoPageController;
  final DownloadController downloadController = inject<DownloadController>();
  final GridObserverController _observerController = GridObserverController();

  final Set<int> _selectedEpisodes = {};
  bool _didJumpToPlayingEpisode = false;

  Road get currentRoadData => videoPageController.roadList[widget.road];
  int get episodeCount => currentRoadData.data.length;

  Set<String> _collectDownloadedUrls() {
    final record = downloadController.getRecord(
      videoPageController.bangumiItem.id,
      videoPageController.currentPlugin.name,
    );
    final downloadedUrls = <String>{};
    if (record != null) {
      for (final entry in record.episodes.entries) {
        if (entry.value.status == DownloadStatus.completed ||
            DownloadStatus.isActive(entry.value.status)) {
          if (entry.value.episodePageUrl.isNotEmpty) {
            downloadedUrls.add(episodeUrlKey(entry.value.episodePageUrl));
          }
        }
      }
    }
    return downloadedUrls;
  }

  @override
  Widget build(BuildContext context) {
    final downloadedUrls = _collectDownloadedUrls();
    final selectableEpisodes = <int>[
      for (int i = 1; i <= episodeCount; i++)
        if (!downloadedUrls
            .contains(episodeUrlKey(currentRoadData.data[i - 1])))
          i,
    ];
    final downloadedCount = episodeCount - selectableEpisodes.length;
    final allSelected = selectableEpisodes.isNotEmpty &&
        _selectedEpisodes.length == selectableEpisodes.length;

    return LayoutBuilder(builder: (context, constraints) {
      // Reserve header, actions and one episode row even on short windows.
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final minSize = (240 * math.max(1.0, textScale) / constraints.maxHeight)
          .clamp(0.3, 1.0);
      return DraggableScrollableSheet(
        initialChildSize: math.max(0.6, minSize),
        minChildSize: minSize,
        maxChildSize: math.max(0.9, minSize),
        expand: false,
        builder: (context, scrollController) {
          _observerController.controller = scrollController;
          if (!_didJumpToPlayingEpisode) {
            _didJumpToPlayingEpisode = true;
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              await Future<void>.delayed(Duration.zero);
              final playbackEpisode = videoPageController.playbackEpisode;
              if (!mounted ||
                  playbackEpisode.road != widget.road ||
                  episodeCount == 0 ||
                  !scrollController.hasClients) {
                return;
              }
              final index =
                  (playbackEpisode.episode - 1).clamp(0, episodeCount - 1);
              await _observerController.jumpTo(
                index: index,
                isFixedHeight: true,
              );
            });
          }
          return Column(
            children: [
              MaterialBottomSheetHeader(
                title: '下载选集',
                description: downloadedCount > 0
                    ? '$episodeCount 集 · 已下载 $downloadedCount 集'
                    : '共 $episodeCount 集',
                onClose: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: GridViewObserver(
                  controller: _observerController,
                  child: GridView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 160,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      mainAxisExtent: 56,
                    ),
                    itemCount: episodeCount,
                    itemBuilder: (context, index) {
                      final episodeNumber = index + 1;
                      final isDownloaded = downloadedUrls
                          .contains(episodeUrlKey(currentRoadData.data[index]));
                      final isSelected =
                          _selectedEpisodes.contains(episodeNumber);
                      return _EpisodeTile(
                        identifier: currentRoadData.identifier[index],
                        isDownloaded: isDownloaded,
                        isSelected: isSelected,
                        onTap: isDownloaded
                            ? null
                            : () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedEpisodes.remove(episodeNumber);
                                  } else {
                                    _selectedEpisodes.add(episodeNumber);
                                  }
                                });
                              },
                      );
                    },
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: SafeArea(
                  top: false,
                  child: _buildActionBar(context, selectableEpisodes, allSelected),
                ),
              ),
            ],
          );
        },
      );
    });
  }

  void _toggleSelectAll(
    BuildContext context,
    List<int> selectableEpisodes,
    bool allSelected,
  ) {
    if (selectableEpisodes.isEmpty) return;
    // Non-Apple behavior is unchanged; Apple selection rows are silent.
    if (!usesAppleDesign(context)) {
      KazumiHaptics.play(KazumiHaptic.selection);
    }
    setState(() {
      _selectedEpisodes.clear();
      if (!allSelected) _selectedEpisodes.addAll(selectableEpisodes);
    });
  }

  /// Selection row: iOS renders a plain tinted "全选/取消全选" text button next
  /// to a capsule primary button; Material keeps the tonal/filled pair.
  Widget _buildActionBar(
    BuildContext context,
    List<int> selectableEpisodes,
    bool allSelected,
  ) {
    final label =
        _selectedEpisodes.isEmpty ? '选择集数' : '下载 ${_selectedEpisodes.length} 集';
    if (usesAppleDesign(context)) {
      final pressSelectAll = selectableEpisodes.isEmpty
          ? null
          : () => _toggleSelectAll(context, selectableEpisodes, allSelected);
      final pressStart = _selectedEpisodes.isEmpty
          ? null
          : () => _startBatchDownload(context);
      return Row(
        children: [
          CupertinoButton(
            minimumSize: const Size(44, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            onPressed: pressSelectAll,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Opacity(opacity: 0, child: Text('取消全选')),
                Text(
                  allSelected ? '取消全选' : '全选',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: CupertinoButton.filled(
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              borderRadius: BorderRadius.circular(24),
              onPressed: pressStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.arrow_down_circle_fill, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
          ),
          onPressed: selectableEpisodes.isEmpty
              ? null
              : () => _toggleSelectAll(context, selectableEpisodes, allSelected),
          // Reserve the widest label to keep the action width stable.
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Opacity(opacity: 0, child: Text('取消全选')),
              Text(allSelected ? '取消全选' : '全选'),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _selectedEpisodes.isEmpty
                ? null
                : () => _startBatchDownload(context),
            icon: Icon(KazumiIcons.downloadRounded.resolve(context)),
            label: Text(label),
          ),
        ),
      ],
    );
  }

  void _startBatchDownload(BuildContext context) {
    Navigator.pop(context);

    final plugin = videoPageController.currentPlugin;
    final bangumiItem = videoPageController.bangumiItem;

    final sortedEpisodes = _selectedEpisodes.toList()..sort();

    for (final episodeNumber in sortedEpisodes) {
      final episodePageUrl = currentRoadData.data[episodeNumber - 1];
      final identifier = currentRoadData.identifier[episodeNumber - 1];

      downloadController.startDownload(
        bangumiId: bangumiItem.id,
        bangumiName: bangumiItem.nameCn.isNotEmpty
            ? bangumiItem.nameCn
            : bangumiItem.name,
        bangumiCover: bangumiItem.images['large'] ?? '',
        pluginName: plugin.name,
        episodeNumber: episodeNumber,
        episodeName: identifier,
        road: widget.road,
        episodePageUrl: episodePageUrl,
      );
    }

    KazumiDialog.showToast(
      message: '已添加 ${sortedEpisodes.length} 集到下载队列，可在下载管理中查看',
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.identifier,
    required this.isDownloaded,
    required this.isSelected,
    this.onTap,
  });

  final String identifier;
  final bool isDownloaded;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final backgroundColor = apple
        ? isDownloaded
            ? design.quaternaryFill
            : isSelected
                ? colorScheme.primary.withValues(alpha: 0.16)
                : design.tertiaryFill
        : isDownloaded
            ? colorScheme.surfaceContainerLow
            : isSelected
                ? colorScheme.secondaryContainer
                : colorScheme.surfaceContainerLow;
    final foregroundColor = isDownloaded
        ? (apple ? design.tertiaryLabel : colorScheme.outline)
        : isSelected
            ? (apple ? colorScheme.primary : colorScheme.onSecondaryContainer)
            : colorScheme.onSurface;
    final radius = BorderRadius.circular(isSelected ? (apple ? 22 : 28) : 14);

    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: radius,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          overlayColor: KazumiDesignTokens.rowOverlay(context),
          onTap: onTap == null
              ? null
              : () {
                  if (!apple) {
                    KazumiHaptics.play(KazumiHaptic.selection);
                  }
                  onTap!();
                },
          child: Stack(
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    identifier,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: foregroundColor),
                  ),
                ),
              ),
              if (isDownloaded)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Icon(
                    apple ? CupertinoIcons.check_mark : Icons.download_done_rounded,
                    size: 14,
                    color: apple ? design.tertiaryLabel : colorScheme.outline,
                  ),
                )
              else
                Positioned(
                  top: 8,
                  right: 8,
                  child: AnimatedScale(
                    scale: isSelected ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOutCubic,
                    child: Icon(
                      apple
                          ? CupertinoIcons.check_mark_circled_solid
                          : KazumiIcons.checkCircleRounded.resolve(context),
                      size: 14,
                      color: apple
                          ? colorScheme.primary
                          : colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
