import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:window_manager/window_manager.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/device.dart';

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
                      icon: Icons.arrow_back_ios_new_rounded,
                      sfSymbol: 'chevron.backward',
                      width: 40,
                      height: 40,
                      iconSize: 17,
                    ),
                  )
                : IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(usesAppleDesign(context)
                        ? CupertinoIcons.back
                        : Icons.arrow_back),
                    iconSize: usesAppleDesign(context) ? 26 : null,
                    color: usesAppleDesign(context)
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ))
            : null);

    return GestureDetector(
      onPanStart: desktop ? (_) => windowManager.startDragging() : null,
      child: AppBar(
        toolbarHeight: _toolbarHeight,
        scrolledUnderElevation: 0.0,
        surfaceTintColor: liquidGlass ? Colors.transparent : null,
        notificationPredicate: notificationPredicate,
        bottom: bottom,
        titleSpacing: titleSpacing,
        title: title != null
            ? EmbeddedNativeControlArea(
                requireOffset: needTopOffset,
                child: title!,
              )
            : null,
        centerTitle: Platform.isIOS,
        actions: appBarActions.map((action) {
          return EmbeddedNativeControlArea(
            requireOffset: needTopOffset,
            child: action,
          );
        }).toList(),
        leadingWidth:
            liquidGlass && leading == null && appBarLeading != null ? 60 : null,
        leading: appBarLeading != null
            ? EmbeddedNativeControlArea(
                requireOffset: needTopOffset,
                child: Center(child: appBarLeading),
              )
            : null,
        backgroundColor:
            backgroundColor ?? (liquidGlass ? Colors.transparent : null),
        flexibleSpace:
            liquidGlass && backgroundColor == null
                ? const LiquidGlassBarBackground()
                : null,
        automaticallyImplyLeading: false,
        systemOverlayStyle: overlayStyleOf(context),
      ),
    );
  }

  double get _toolbarHeight =>
      (toolbarHeight ?? kToolbarHeight) +
      (needTopOffset ? EmbeddedNativeControlArea.offset : 0.0);

  @override
  Size get preferredSize =>
      Size.fromHeight(_toolbarHeight + (bottom?.preferredSize.height ?? 0));
}
