import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:window_manager/window_manager.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';
import 'package:kazumi/utils/kazumi_icons.dart';

class SysAppBar extends StatelessWidget implements PreferredSizeWidget {
  final double? toolbarHeight;
  final Widget? title;
  final double? titleSpacing;
  final Color? backgroundColor;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;
  final bool needTopOffset;
  final bool automaticallyImplyLeading;
  final bool showWindowButton;
  final ScrollNotificationPredicate notificationPredicate;

  const SysAppBar({
    super.key,
    this.toolbarHeight,
    this.title,
    this.titleSpacing,
    this.backgroundColor,
    this.actions,
    this.bottom,
    this.leading,
    this.needTopOffset = true,
    this.automaticallyImplyLeading = true,
    this.showWindowButton = true,
    this.notificationPredicate = defaultScrollNotificationPredicate,
  });

  static SystemUiOverlayStyle overlayStyleOf(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      // Android reads the icon brightness; iOS reads the brightness of the
      // area behind the status bar and derives the icon style from it. Both
      // must move together, otherwise a forced light/dark theme loses its
      // status bar contrast on iOS.
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    );
  }

  /// Dynamic Type factor from the platform, the same source [MediaQuery]
  /// derives its text scaler from on device. `PreferredSizeWidget` heights are
  /// read by the enclosing [Scaffold] without a [BuildContext], so the height
  /// must come from the platform dispatcher to stay in sync with the title.
  static double get _textScaleFactor => WidgetsBinding
      .instance
      .platformDispatcher
      .textScaleFactor
      .clamp(1.0, 4.0)
      .toDouble();

  /// Test hook so widget tests on non-Apple hosts can exercise the Apple
  /// Dynamic Type layout without changing [Platform] checks.
  @visibleForTesting
  static bool debugAppleLayoutOverride = false;

  /// Whether the Apple Dynamic Type navigation bar layout applies. Non-Apple
  /// platforms keep the original fixed-height Material bar.
  static bool get _appleLayout =>
      isAppleDesignPlatform || debugAppleLayoutOverride;

  /// Navigation bar height for the current Dynamic Type size: the bar keeps
  /// room for two full lines of the scaled 17 pt title. An explicit
  /// [SysAppBar.toolbarHeight] acts as a floor, so custom bars (search field,
  /// pickers) keep their own layout until large text needs more room.
  static double _heightFor(double? explicit, bool needTopOffset) {
    final offset = needTopOffset ? EmbeddedNativeControlArea.offset : 0.0;
    if (!_appleLayout) {
      return (explicit ?? kToolbarHeight) + offset;
    }
    final scale = _textScaleFactor;
    final twoLineTitle =
        kToolbarHeight + math.max(0.0, scale - 1) * 17 * (22 / 17) * 2;
    final base = math.max(explicit ?? kToolbarHeight, twoLineTitle);
    return base + offset;
  }

  @override
  Size get preferredSize => Size.fromHeight(
    _heightFor(toolbarHeight, needTopOffset) +
        (bottom?.preferredSize.height ?? 0),
  );

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop();
    final appBarActions = <Widget>[...?actions];
    if (desktop) {
      if (showWindowButton && !DesktopWindowConfig.showWindowButton) {
        appBarActions.add(CloseButton(onPressed: () => windowManager.close()));
      }
      appBarActions.add(const SizedBox(width: 8));
    }
    final liquidGlass = isLiquidGlassEnabled(context);
    final appBarLeading =
        leading ??
        (automaticallyImplyLeading &&
                (ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? (liquidGlass
                  ? Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: LiquidGlassCapsuleButton(
                        tooltip: '返回',
                        onPressed: () => Navigator.maybePop(context),
                        icon: KazumiIcons.arrowBackIosNewRounded.resolve(context),
                        width: 40,
                        height: 40,
                        iconSize: 17,
                      ),
                    )
                  : IconButton(
                      onPressed: () => Navigator.maybePop(context),
                      icon: Icon(
                        usesAppleDesign(context)
                            ? CupertinoIcons.back
                            : KazumiIcons.arrowBack.resolve(context),
                      ),
                      iconSize: usesAppleDesign(context) ? 26 : null,
                      color: usesAppleDesign(context)
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ))
            : null);

    final apple = _appleLayout || usesAppleDesign(context);
    final appleTitleMedia = apple ? MediaQuery.maybeOf(context) : null;

    return GestureDetector(
      onPanStart: desktop ? (_) => windowManager.startDragging() : null,
      child: AppBar(
        toolbarHeight: _heightFor(toolbarHeight, needTopOffset),
        scrolledUnderElevation: 0.0,
        surfaceTintColor: liquidGlass ? Colors.transparent : null,
        notificationPredicate: notificationPredicate,
        bottom: bottom,
        titleSpacing: titleSpacing,
        title: title != null
            ? EmbeddedNativeControlArea(
                requireOffset: needTopOffset,
                child: apple
                    ? DefaultTextStyle.merge(
                        softWrap: true,
                        // AppBar's default title style is single-line; allow
                        // the title to wrap onto the second line that the
                        // Dynamic Type toolbar height above reserves.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        // Material's AppBar clamps its title to 1.34x to keep
                        // Material's hierarchy; Apple navigation bars follow
                        // Dynamic Type, so re-apply the unclamped route
                        // MediaQuery captured above AppBar.
                        child: appleTitleMedia != null
                            ? MediaQuery(data: appleTitleMedia, child: title!)
                            : title!,
                      )
                    : title!,
              )
            : null,
        centerTitle: usesAppleDesign(context),
        actions: appBarActions.map((action) {
          return EmbeddedNativeControlArea(
            requireOffset: needTopOffset,
            child: action,
          );
        }).toList(),
        leadingWidth: liquidGlass && leading == null && appBarLeading != null
            ? 60
            : null,
        leading: appBarLeading != null
            ? EmbeddedNativeControlArea(
                requireOffset: needTopOffset,
                child: Center(child: appBarLeading),
              )
            : null,
        backgroundColor:
            backgroundColor ?? (liquidGlass ? Colors.transparent : null),
        flexibleSpace: liquidGlass && backgroundColor == null
            ? const KazumiNavBarBackground()
            : null,
        automaticallyImplyLeading: false,
        systemOverlayStyle: overlayStyleOf(context),
      ),
    );
  }
}

