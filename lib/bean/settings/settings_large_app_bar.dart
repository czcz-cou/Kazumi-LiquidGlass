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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final design = KazumiDesignTokens.of(context);
    final apple = design.apple;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final scope = SettingsPaneScope.of(context);
    final embedded = scope?.embedded ?? false;
    final showBack = showBackButton ?? scope?.hasBackButton(context) ?? true;
    final showClose =
        showWindowButton &&
        !embedded &&
        isDesktop() &&
        !DesktopWindowConfig.showWindowButton;
    final toolbarHeight =
        _toolbarHeight + (embedded ? 0 : EmbeddedNativeControlArea.offset);
    final headline = 44 * scale + (subtitle == null ? 0 : 24 * scale) + 20;
    final small = embedded || searchField != null;
    // iOS collapses a large title into a centered 17pt semibold inline title.
    final centerCollapsedTitle = apple && !embedded && searchField == null;
    final subtitleStyle = apple
        ? text.bodyMedium?.copyWith(color: design.secondaryLabel)
        : text.titleMedium?.copyWith(color: colors.onSurfaceVariant);
    final embeddedSubtitleStyle = apple
        ? text.bodySmall?.copyWith(color: design.secondaryLabel)
        : text.labelMedium?.copyWith(color: colors.onSurfaceVariant);
    Widget control(Widget child) =>
        EmbeddedNativeControlArea(requireOffset: !embedded, child: child);
    final backButton = showBack
        ? (apple
            ? (isLiquidGlassEnabled(context)
                ? LiquidGlassCapsuleButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed:
                        scope?.onBack ?? () => Navigator.maybePop(context),
                    icon: CupertinoIcons.back,
                    sfSymbol: 'chevron.backward',
                    width: 40,
                    height: 40,
                    iconSize: 17,
                  )
                : IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).backButtonTooltip,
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
          : (apple ? design.groupedBackground : null),
      centerTitle: centerCollapsedTitle,
      systemOverlayStyle: SysAppBar.overlayStyleOf(context),
      toolbarHeight: toolbarHeight,
      expandedHeight: small ? toolbarHeight : toolbarHeight + headline,
      leading: backButton != null
          ? control(Center(child: backButton))
          : null,
      titleSpacing: embedded ? null : 0,
      title: control(
        searchField ??
            DragToMoveArea(
              child: _CollapseFade(
                showCollapsed: true,
                child: centerCollapsedTitle
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: apple ? text.titleMedium : null,
                          ),
                          if (embedded && subtitle != null)
                            Text(
                              subtitle!,
                              style: embeddedSubtitleStyle,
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
                              style: apple ? text.titleMedium : null,
                            ),
                            if (embedded && subtitle != null)
                              Text(
                                subtitle!,
                                style: embeddedSubtitleStyle,
                              ),
                          ],
                        ),
                      ),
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
          ? null
          : DragToMoveArea(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.bottomLeft,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: _CollapseFade(
                    showCollapsed: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: subtitleStyle,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _CollapseFade extends StatelessWidget {
  const _CollapseFade({required this.showCollapsed, required this.child});

  final bool showCollapsed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) return child;
    final range = settings.maxExtent - settings.minExtent;
    final t = range <= 0
        ? 1.0
        : 1 - ((settings.currentExtent - settings.minExtent) / range);
    final opacity = showCollapsed ? (t - 0.6) / 0.4 : 1 - t / 0.6;
    return ExcludeSemantics(
      excluding: opacity <= 0,
      child: Opacity(opacity: opacity.clamp(0, 1), child: child),
    );
  }
}
