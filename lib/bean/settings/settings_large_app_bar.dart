import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/appbar/drag_to_move_bar.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';
import 'package:window_manager/window_manager.dart' show windowManager;

class SettingsLargeAppBar extends StatelessWidget {
  const SettingsLargeAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.searchField,
    this.showWindowButton = true,
    this.showBackButton,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Replaces the titles and keeps the bar collapsed.
  final Widget? searchField;

  /// False when another pane holds the top right corner of the window.
  final bool showWindowButton;

  /// Overrides whether the back chevron is shown (root tab pages hide it).
  final bool? showBackButton;

  static const _toolbarHeight = 64.0;

  Widget _buildCollapsedTitle({
    required TextTheme text,
    required bool apple,
    required bool embedded,
    required String? subtitle,
    required bool centerCollapsedTitle,
    required TextStyle? embeddedSubtitleStyle,
  }) {
    return _CollapseFade(
      showCollapsed: true,
      builder: (context, opacity) {
        final defaultStyle = DefaultTextStyle.of(context).style;
        final baseTitleStyle = apple ? text.titleMedium : defaultStyle;
        final titleColor = baseTitleStyle?.color ??
            KazumiDesignTokens.of(context).label;
        final fadedTitleStyle = baseTitleStyle?.copyWith(
          color: titleColor.withValues(alpha: titleColor.a * opacity),
        );
        final subtitleColor = embeddedSubtitleStyle?.color;
        final fadedSubtitleStyle = embeddedSubtitleStyle?.copyWith(
          color: subtitleColor?.withValues(alpha: subtitleColor.a * opacity),
        );
        return centerCollapsedTitle
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: fadedTitleStyle,
                  ),
                  if (embedded && subtitle != null)
                    Text(
                      subtitle,
                      maxLines: apple ? 1 : null,
                      overflow: apple ? TextOverflow.ellipsis : null,
                      style: fadedSubtitleStyle,
                    ),
                ],
              )
            : SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: apple ? 1 : null,
                      overflow: apple ? TextOverflow.ellipsis : null,
                      style: fadedTitleStyle,
                    ),
                    if (embedded && subtitle != null)
                      Text(
                        subtitle,
                        maxLines: apple ? 1 : null,
                        overflow: apple ? TextOverflow.ellipsis : null,
                        style: fadedSubtitleStyle,
                      ),
                  ],
                ),
              );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final textScaler = MediaQuery.textScalerOf(context);
    final scale = textScaler.scale(16) / 16;
    final scope = SettingsPaneScope.of(context);
    final embedded = scope?.embedded ?? false;
    final liquidGlass = !embedded && isLiquidGlassEnabled(context);
    final showBack = showBackButton ?? scope?.hasBackButton(context) ?? true;
    final showClose =
        showWindowButton &&
        !embedded &&
        isDesktop() &&
        !DesktopWindowConfig.showWindowButton;
    final topOffset = embedded ? 0.0 : EmbeddedNativeControlArea.offset;
    final baseToolbarHeight = _toolbarHeight + topOffset;
    final small = embedded || searchField != null;
    // iOS collapses a large title into a centered 17pt semibold inline title.
    final centerCollapsedTitle = apple && !embedded && searchField == null;
    final subtitleStyle = apple
        ? text.bodyMedium?.copyWith(color: design.secondaryLabel)
        : text.titleMedium?.copyWith(color: colors.onSurfaceVariant);
    final embeddedSubtitleStyle = apple
        ? text.bodySmall?.copyWith(color: design.secondaryLabel)
        : text.labelMedium?.copyWith(color: colors.onSurfaceVariant);
    // UIKit's inline navigation-bar title follows Dynamic Type just like the
    // large title (it is not pinned to 17 pt); long titles truncate with an
    // ellipsis. Grow the toolbar so the scaled line never clips.
    double measureSingleLine(TextStyle? style, String value) {
      if (style == null) return 0;
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: Directionality.of(context),
        textScaler: textScaler,
        maxLines: 1,
      )..layout(maxWidth: math.max(120.0, MediaQuery.sizeOf(context).width - 96));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final collapsedTitleHeight = apple
        ? measureSingleLine(text.titleMedium, title) +
              (embedded && subtitle != null
                  ? 4 + measureSingleLine(embeddedSubtitleStyle, subtitle!)
                  : 0)
        : 0.0;
    final toolbarHeight = apple
        ? math.max(baseToolbarHeight, collapsedTitleHeight + 16 + topOffset)
        : baseToolbarHeight;
    // Apple large titles use SF Large Title (34 pt emphasized). The headline
    // block is measured at the current Dynamic Type size so the title and the
    // subtitle can wrap instead of being ellipsized when text is enlarged.
    final largeTitleStyle = apple
        ? text.displayLarge
        : text.displaySmall?.copyWith(fontWeight: FontWeight.w700);
    double measuredHeight(TextStyle? style, String value) {
      if (style == null) return 0;
      final painter =
          TextPainter(
            text: TextSpan(text: value, style: style),
            textDirection: Directionality.of(context),
            textScaler: textScaler,
            maxLines: 3,
          )..layout(
            maxWidth: math.max(120.0, MediaQuery.sizeOf(context).width - 32),
          );
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final subtitleText = subtitle;
    final headline = apple
        ? measuredHeight(largeTitleStyle, title) +
              (subtitleText == null
                  ? 0
                  : measuredHeight(subtitleStyle, subtitleText) + 4) +
              20
        : 44 * scale + (subtitleText == null ? 0 : 24 * scale) + 20;
    Widget control(Widget child) =>
        EmbeddedNativeControlArea(requireOffset: !embedded, child: child);
    final backButton = showBack
        ? (apple
              ? (isLiquidGlassEnabled(context)
                    ? LiquidGlassCapsuleButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onPressed:
                            scope?.onBack ?? () => Navigator.maybePop(context),
                        icon: CupertinoIcons.back,
                        width: 40,
                        height: 40,
                        iconSize: 17,
                      )
                    : IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onPressed:
                            scope?.onBack ?? () => Navigator.maybePop(context),
                        icon: const Icon(CupertinoIcons.back, size: 26),
                        color: colors.primary,
                      ))
              : BackButton(onPressed: scope?.onBack))
        : null;
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: embedded
          ? theme.scaffoldBackgroundColor
          : (liquidGlass
                ? Colors.transparent
                : (apple ? design.groupedBackground : null)),
      centerTitle: centerCollapsedTitle,
      systemOverlayStyle: SysAppBar.overlayStyleOf(context),
      toolbarHeight: toolbarHeight,
      expandedHeight: small ? toolbarHeight : toolbarHeight + headline,
      leading: backButton != null ? control(Center(child: backButton)) : null,
      titleSpacing: embedded ? null : 0,
      title: control(
        searchField ??
            DragToMoveArea(
              // UIKit's inline title participates in Dynamic Type and truncates
              // when it no longer fits the grown toolbar.
              child: _buildCollapsedTitle(
                text: text,
                apple: apple,
                embedded: embedded,
                subtitle: subtitle,
                centerCollapsedTitle: centerCollapsedTitle,
                embeddedSubtitleStyle: embeddedSubtitleStyle,
              ),
            ),
      ),
      actions: [
        for (final action in actions) control(action),
        if (showClose) CloseButton(onPressed: () => windowManager.close()),
        if (searchField == null || showClose)
          const SizedBox(width: 8)
        else if (!embedded)
          const SizedBox(width: 16),
      ],
      flexibleSpace: small
          ? (liquidGlass ? const KazumiNavBarBackground() : null)
          : Stack(
              fit: StackFit.expand,
              children: [
                if (liquidGlass) const KazumiNavBarBackground(),
                DragToMoveArea(
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.bottomLeft,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: _CollapseFade(
                        showCollapsed: false,
                        builder: (context, opacity) {
                          final largeBase = largeTitleStyle ?? const TextStyle();
                          final subtitleBase = subtitleStyle ?? const TextStyle();
                          final largeColor =
                              largeBase.color ??
                              KazumiDesignTokens.of(context).label;
                          final subtitleColor =
                              subtitleBase.color ??
                              KazumiDesignTokens.of(context).secondaryLabel;
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: apple ? 3 : 1,
                                  overflow: apple ? null : TextOverflow.ellipsis,
                                  style: largeBase.copyWith(
                                    color: largeColor.withValues(
                                      alpha: largeColor.a * opacity,
                                    ),
                                  ),
                                ),
                                if (subtitle != null)
                                  Text(
                                    subtitle!,
                                    maxLines: apple ? 2 : 1,
                                    overflow: apple
                                        ? null
                                        : TextOverflow.ellipsis,
                                    style: subtitleBase.copyWith(
                                      color: subtitleColor.withValues(
                                        alpha: subtitleColor.a * opacity,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Fades text by applying alpha directly to its colour, avoiding the
/// per-frame saveLayer that an [Opacity] widget would introduce while the
/// large title collapses.
class _CollapseFade extends StatelessWidget {
  const _CollapseFade({
    required this.showCollapsed,
    required this.builder,
  });

  final bool showCollapsed;
  final Widget Function(BuildContext context, double opacity) builder;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) return builder(context, 1.0);
    final range = settings.maxExtent - settings.minExtent;
    final t = range <= 0
        ? 1.0
        : 1 - ((settings.currentExtent - settings.minExtent) / range);
    final opacity = (showCollapsed ? (t - 0.6) / 0.4 : 1 - t / 0.6)
        .clamp(0.0, 1.0)
        .toDouble();
    return ExcludeSemantics(
      excluding: opacity <= 0,
      child: builder(context, opacity),
    );
  }
}
