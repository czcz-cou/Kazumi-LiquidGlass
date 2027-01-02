import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/utils/apple_design.dart';

/// Unified iOS large-title navigation bar for the four tabs and the info page.
///
/// * Expanded: SF Large Title (34 pt Bold), left aligned.
/// * Collapsed: 17 pt Semibold, centered inline title that follows Dynamic Type
///   and truncates with an ellipsis when it no longer fits.
/// * Both titles fade by writing alpha directly into the text colour instead of
///   wrapping them in an [Opacity] layer.
class KazumiLargeTitleBar extends StatelessWidget {
  const KazumiLargeTitleBar({
    super.key,
    required this.title,
    this.titleBuilder,
    this.subtitle,
    this.onSubtitleTap,
    this.actions = const <Widget>[],
    this.leading,
    this.leadingWidth,
    this.bottom,
    this.backgroundColor,
    this.expandedHeight,
    this.expandedContent,
    this.flexibleBackground,
    this.stretch = false,
    this.showNavBarBackground = true,
    this.centerCollapsedTitle = true,
    this.largeTitleMaxLines = 3,
    this.toolbarHeight,
    this.expandedContentHeight,
  });

  /// Plain title used for measuring and as the default title widget.
  final String title;

  /// Optional custom title builder. Receives the exact style (including the
  /// current collapse alpha) so interactive titles such as the popular tag
  /// menu stay unified with the 34/17 pt ramp.
  final Widget Function(BuildContext context, TextStyle style)? titleBuilder;

  final String? subtitle;
  final VoidCallback? onSubtitleTap;
  final List<Widget> actions;
  final Widget? leading;
  final double? leadingWidth;
  final PreferredSizeWidget? bottom;
  final Color? backgroundColor;

  /// Explicit total expanded height (without the status-bar padding added by
  /// [SliverAppBar]); when null it is measured from the large title.
  final double? expandedHeight;

  /// Optional content laid out below the large title (e.g. the info page hero
  /// card). When set, [expandedHeight] should also be provided.
  final Widget? expandedContent;

  /// Optional background behind the bar (e.g. the info page cover art).
  final Widget? flexibleBackground;
  final bool stretch;
  final bool showNavBarBackground;
  final bool centerCollapsedTitle;
  final int largeTitleMaxLines;

  /// Optional minimum toolbar height (e.g. macOS window-control offset).
  final double? toolbarHeight;

  /// Height of [expandedContent]; defaults to 308 (info hero card + gap).
  final double? expandedContentHeight;

  static const double _baseToolbarHeight = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final design = KazumiDesignTokens.of(context);
    final liquidGlass = isLiquidGlassEnabled(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final screenWidth = MediaQuery.sizeOf(context).width;

    final largeTitleStyle = AppleTextStyles.largeTitleEmphasized.copyWith(
      color: design.label,
    );
    final collapsedStyle =
        (theme.textTheme.titleMedium ??
                AppleTextStyles.headline.copyWith(fontWeight: FontWeight.w600))
            .copyWith(fontWeight: FontWeight.w600, color: design.label);
    final subtitleStyle =
        (theme.textTheme.bodyMedium ?? AppleTextStyles.subheadline).copyWith(
          color: design.secondaryLabel,
        );

    double measure(
      TextStyle style,
      String value, {
      required int maxLines,
      required double maxWidth,
      TextOverflow? overflow,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: Directionality.of(context),
        textScaler: textScaler,
        maxLines: maxLines,
        ellipsis: overflow == TextOverflow.ellipsis ? '…' : null,
      )..layout(maxWidth: math.max(80.0, maxWidth));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final collapsedTitleHeight = measure(
      collapsedStyle,
      title,
      maxLines: 1,
      maxWidth: math.max(120.0, screenWidth - (leading != null ? 96 : 32) - 96),
      overflow: TextOverflow.ellipsis,
    );
    final effectiveToolbarHeight = math.max(
      toolbarHeight ?? _baseToolbarHeight,
      collapsedTitleHeight + 16,
    );
    final largeTitleHeight = measure(
      largeTitleStyle,
      title,
      maxLines: largeTitleMaxLines,
      maxWidth: math.max(120.0, screenWidth - 32),
    );
    final subtitleHeight = subtitle == null
        ? 0.0
        : measure(
                subtitleStyle,
                subtitle!,
                maxLines: 2,
                maxWidth: math.max(120.0, screenWidth - 32),
              ) +
              2;
    final largeBlockHeight = largeTitleHeight + subtitleHeight + 12;
    final bottomHeight = bottom?.preferredSize.height ?? 0.0;
    final computedExpandedHeight = expandedContent == null
        ? effectiveToolbarHeight + largeBlockHeight + bottomHeight
        : (expandedHeight ??
              effectiveToolbarHeight +
                  largeBlockHeight +
                  (expandedContentHeight ?? 308) +
                  bottomHeight);
    final effectiveExpandedHeight = expandedHeight ?? computedExpandedHeight;

    Widget buildTitle({
      required BuildContext context,
      required TextStyle style,
      required double opacity,
      required int maxLines,
      TextOverflow? overflow,
      TextAlign textAlign = TextAlign.start,
    }) {
      final color = style.color ?? design.label;
      final fadedStyle = style.copyWith(
        color: color.withValues(alpha: color.a * opacity),
      );
      final custom = titleBuilder;
      if (custom != null) return custom(context, fadedStyle);
      return Text(
        title,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        style: fadedStyle,
      );
    }

    return SliverAppBar(
      pinned: true,
      stretch: stretch,
      automaticallyImplyLeading: false,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor:
          backgroundColor ??
          (liquidGlass ? Colors.transparent : design.groupedBackground),
      centerTitle: centerCollapsedTitle,
      toolbarHeight: effectiveToolbarHeight,
      expandedHeight: effectiveExpandedHeight,
      leadingWidth: leading == null ? null : (leadingWidth ?? 44),
      leading: leading,
      titleSpacing: leading == null ? 16 : 0,
      title: _CollapsedTitleBuilder(
        builder: (opacity) => buildTitle(
          context: context,
          style: collapsedStyle,
          opacity: opacity,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: centerCollapsedTitle ? TextAlign.center : TextAlign.start,
        ),
      ),
      actions: actions,
      bottom: bottom,
      flexibleSpace: Stack(
        fit: StackFit.expand,
        children: [
          if (flexibleBackground != null)
            Positioned.fill(child: IgnorePointer(child: flexibleBackground!)),
          if (showNavBarBackground && liquidGlass && backgroundColor == null)
            const KazumiNavBarBackground(),
          _LargeTitleLayout(
            toolbarHeight: effectiveToolbarHeight,
            bottomHeight: bottomHeight,
            hasExpandedContent: expandedContent != null,
            largeBlockHeight: largeBlockHeight,
            expandedContentHeight: expandedContentHeight ?? 308,
            largeTitle: (opacity) => buildTitle(
              context: context,
              style: largeTitleStyle,
              opacity: opacity,
              maxLines: largeTitleMaxLines,
            ),
            subtitle: subtitle == null
                ? null
                : (opacity) {
                    final color = subtitleStyle.color ?? design.secondaryLabel;
                    final faded = subtitleStyle.copyWith(
                      color: color.withValues(alpha: color.a * opacity),
                    );
                    final label = Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: faded,
                    );
                    if (onSubtitleTap == null) return label;
                    return Semantics(
                      button: true,
                      label: subtitle,
                      onTap: onSubtitleTap,
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onSubtitleTap,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: label),
                            const SizedBox(width: 4),
                            Icon(
                              CupertinoIcons.chevron_down,
                              size: 13,
                              color: color.withValues(alpha: color.a * opacity),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
            expandedContent: expandedContent,
          ),
        ],
      ),
    );
  }
}

class _CollapsedTitleBuilder extends StatelessWidget {
  const _CollapsedTitleBuilder({required this.builder});

  final Widget Function(double opacity) builder;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final double opacity;
    if (settings == null) {
      opacity = 0;
    } else {
      final range = settings.maxExtent - settings.minExtent;
      final collapsed = range <= 0
          ? 1.0
          : 1 - ((settings.currentExtent - settings.minExtent) / range);
      opacity = ((collapsed - 0.6) / 0.4).clamp(0.0, 1.0);
    }
    return ExcludeSemantics(
      excluding: opacity <= 0.01,
      child: builder(opacity),
    );
  }
}

class _LargeTitleLayout extends StatelessWidget {
  const _LargeTitleLayout({
    required this.toolbarHeight,
    required this.bottomHeight,
    required this.largeBlockHeight,
    required this.expandedContentHeight,
    required this.hasExpandedContent,
    required this.largeTitle,
    this.subtitle,
    this.expandedContent,
  });

  final double toolbarHeight;
  final double bottomHeight;
  final double largeBlockHeight;
  final double expandedContentHeight;
  final bool hasExpandedContent;
  final Widget Function(double opacity) largeTitle;
  final Widget Function(double opacity)? subtitle;
  final Widget? expandedContent;

  @override
  Widget build(BuildContext context) {
    return _LargeTitleFadeBuilder(
      builder: (opacity) {
        final titleBlock = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            largeTitle(opacity),
            if (subtitle != null) subtitle!(opacity),
          ],
        );
        return SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final available = constraints.maxHeight;
              final contentAvailable = available - toolbarHeight - bottomHeight;
              if (contentAvailable <= 0.5) {
                return const SizedBox.expand();
              }
              if (hasExpandedContent) {
                final titleHeight = contentAvailable < largeBlockHeight
                    ? contentAvailable
                    : largeBlockHeight;
                final heroHeight = contentAvailable - largeBlockHeight;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      top: toolbarHeight,
                      left: 0,
                      right: 0,
                      height: titleHeight,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minHeight: 0,
                          maxHeight: largeBlockHeight,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: titleBlock,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (heroHeight > 0.5)
                      Positioned(
                        top: toolbarHeight + largeBlockHeight,
                        left: 0,
                        right: 0,
                        height: heroHeight,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: 0,
                            maxHeight: expandedContentHeight,
                            child: expandedContent ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],
                );
              }
              return Padding(
                padding: EdgeInsets.only(
                  top: toolbarHeight,
                  bottom: bottomHeight + 8,
                  left: 16,
                  right: 16,
                ),
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.bottomLeft,
                    minHeight: 0,
                    maxHeight: double.infinity,
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: titleBlock,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _LargeTitleFadeBuilder extends StatelessWidget {
  const _LargeTitleFadeBuilder({required this.builder});

  final Widget Function(double opacity) builder;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) return builder(1);
    final range = settings.maxExtent - settings.minExtent;
    final collapsed = range <= 0
        ? 1.0
        : 1 - ((settings.currentExtent - settings.minExtent) / range);
    final opacity = (1 - collapsed / 0.6).clamp(0.0, 1.0);
    return ExcludeSemantics(excluding: opacity <= 0, child: builder(opacity));
  }
}
