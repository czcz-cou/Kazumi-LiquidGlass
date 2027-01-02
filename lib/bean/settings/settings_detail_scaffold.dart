import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/utils/apple_design.dart';

class SettingsPaneScope extends InheritedWidget {
  const SettingsPaneScope({
    super.key,
    required this.embedded,
    required this.showBackButton,
    required this.onBack,
    required super.child,
  });

  final bool embedded;
  final bool showBackButton;
  final VoidCallback onBack;

  static SettingsPaneScope? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SettingsPaneScope>();
  }

  bool hasBackButton(BuildContext context) =>
      !embedded ||
      showBackButton ||
      (ModalRoute.of(context)?.impliesAppBarDismissal ?? false);

  @override
  bool updateShouldNotify(SettingsPaneScope oldWidget) {
    return embedded != oldWidget.embedded ||
        showBackButton != oldWidget.showBackButton ||
        onBack != oldWidget.onBack;
  }
}

class SettingsDetailScaffold extends StatelessWidget {
  const SettingsDetailScaffold({
    super.key,
    required this.title,
    required this.body,
  });

  final Widget title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final scope = SettingsPaneScope.of(context);
    final design = KazumiDesignTokens.of(context);
    final colors = Theme.of(context).colorScheme;
    final PreferredSizeWidget appBar;

    if (scope != null && scope.embedded) {
      final leading = scope.hasBackButton(context)
          ? (design.apple
              ? LiquidGlassActionButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: scope.onBack,
                  icon: CupertinoIcons.back,
                  glassIconSize: 17,
                  fallbackIconSize: 26,
                  fallbackColor: colors.primary,
                )
              : BackButton(onPressed: scope.onBack))
          : null;
      appBar = AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        leading: leading,
        title: title,
      );
    } else {
      final leading = scope == null
          ? null
          : (design.apple
              ? LiquidGlassActionButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: scope.onBack,
                  icon: CupertinoIcons.back,
                  glassIconSize: 17,
                  fallbackIconSize: 26,
                  fallbackColor: colors.primary,
                )
              : BackButton(onPressed: scope.onBack));
      appBar = SysAppBar(
        toolbarHeight: 64,
        title: title,
        titleSpacing: scope == null ? null : 0,
        leading: leading,
      );
    }

    // Keep routed panes opaque during transitions.
    return Scaffold(appBar: appBar, body: body);
  }
}
