import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/embedded_native_control_area.dart';
import 'package:kazumi/bean/widget/ios_motion.dart';
import 'package:kazumi/bean/widget/liquid_glass.dart';
import 'package:kazumi/navigation.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/router.dart';
import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/haptics.dart';

class ScaffoldMenu extends StatefulWidget {
  const ScaffoldMenu({super.key, required this.location});

  final String location;

  @override
  State<ScaffoldMenu> createState() => _ScaffoldMenu();
}

class _ScaffoldMenu extends State<ScaffoldMenu> with RouteAware {
  final _outletKey = GlobalKey<RouterOutletState>();
  late int _selectedIndex = menu.indexForPath(widget.location);
  DateTime? _lastExitPromptAt;

  /// The shell sits at the bottom of the root stack and stays mounted while
  /// other pages cover it, so it publishes that state for its subtree.
  ///
  /// Held in a notifier rather than widget state: flipping it with `setState`
  /// rebuilt the whole shell (Scaffold, tab bar, outlet) on the very frame a
  /// pushed page's transition starts (and again on pop), adding work to the
  /// first transition frame. Only [RouteVisibility] and its dependents react.
  final ValueNotifier<bool> _covered = ValueNotifier<bool>(false);

  @override
  void didUpdateWidget(covariant ScaffoldMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      _selectedIndex = menu.indexForPath(widget.location);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      rootRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    rootRouteObserver.unsubscribe(this);
    _covered.dispose();
    super.dispose();
  }

  @override
  void didPushNext() => _setCovered(true);

  @override
  void didPopNext() => _setCovered(false);

  void _setCovered(bool value) {
    if (!mounted) {
      return;
    }
    _covered.value = value;
  }

  void _selectDestination(int index) {
    _lastExitPromptAt = null;
    if (index == _selectedIndex) {
      return;
    }
    final outlet = _outletKey.currentState;
    if (outlet == null) return;
    outlet.navigate('/tab${menu.getPath(index)}/');
    setState(() => _selectedIndex = index);
  }

  void _handleSystemBack(BuildContext context) {
    if (_outletKey.currentState?.maybePop() ?? false) {
      _lastExitPromptAt = null;
      return;
    }

    if (_selectedIndex != 0) {
      _selectDestination(0);
      return;
    }

    final now = DateTime.now();
    final lastPromptAt = _lastExitPromptAt;
    if (lastPromptAt == null ||
        now.difference(lastPromptAt) > const Duration(seconds: 2)) {
      _lastExitPromptAt = now;
      KazumiDialog.showToast(message: '再按一次退出应用', context: context);
      return;
    }

    _lastExitPromptAt = null;
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _covered,
      builder: (context, covered, child) => RouteVisibility(
        isCovered: covered,
        child: child!,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _handleSystemBack(context);
          }
        },
        child: OrientationBuilder(
          builder: (context, orientation) {
            return orientation == Orientation.portrait
                ? _bottomMenu(context, _selectedIndex)
                : _sideMenu(context, _selectedIndex);
          },
        ),
      ),
    );
  }

  Widget _outlet(BuildContext context, {BorderRadius? borderRadius}) {
    Widget child = NotificationListener<NavigationNotification>(
      // A non-poppable outlet must not override the shell's PopScope state.
      onNotification: (notification) => !notification.canHandlePop,
      child: RouterOutlet(key: _outletKey),
    );
    if (borderRadius != null) {
      final scrolledColor = Theme.of(context).colorScheme.surfaceContainer;
      child = AppBarTheme(
        data: AppBarTheme.of(context).copyWith(
          shape: const _PaneAppBarShape(),
          // At rest the shape must not cover content below the bar.
          backgroundColor: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.scrolledUnder)
                ? scrolledColor
                : Colors.transparent,
          ),
        ),
        child: ClipRRect(borderRadius: borderRadius, child: child),
      );
    }
    return child;
  }

  Widget _bottomMenu(BuildContext context, int selectedIndex) {
    final apple = usesAppleDesign(context);
    if (isLiquidGlassEnabled(context)) {
      final bottomInset = LiquidGlassTabBar.totalHeightFor(context);
      return Scaffold(
        extendBody: true,
        body: LiquidGlassTabBarInset(
          bottomInset: bottomInset,
          child: _outlet(context),
        ),
        bottomNavigationBar: LiquidGlassTabBar(
          items: const <LiquidGlassTabItem>[
            LiquidGlassTabItem(
              selectedIcon: CupertinoIcons.house_fill,
              icon: CupertinoIcons.house,
              sfSymbol: 'house.fill',
              label: '推荐',
            ),
            LiquidGlassTabItem(
              selectedIcon: CupertinoIcons.calendar,
              icon: CupertinoIcons.calendar,
              sfSymbol: 'calendar',
              label: '时间表',
            ),
            LiquidGlassTabItem(
              selectedIcon: CupertinoIcons.heart_fill,
              icon: CupertinoIcons.heart,
              sfSymbol: 'heart.fill',
              label: '追番',
            ),
            LiquidGlassTabItem(
              selectedIcon: CupertinoIcons.person_fill,
              icon: CupertinoIcons.person,
              sfSymbol: 'person.fill',
              label: '我的',
            ),
          ],
          selectedIndex: selectedIndex,
          onDestinationSelected: _selectDestination,
        ),
      );
    }
    return Scaffold(
      body: _outlet(context),
      bottomNavigationBar: NavigationBar(
        destinations: <Widget>[
          NavigationDestination(
            selectedIcon: Icon(apple ? CupertinoIcons.house_fill : Icons.home),
            icon: Icon(apple ? CupertinoIcons.house : Icons.home_outlined),
            label: '推荐',
          ),
          NavigationDestination(
            selectedIcon: Icon(apple ? CupertinoIcons.calendar : Icons.timeline),
            icon: Icon(apple ? CupertinoIcons.calendar : Icons.timeline_outlined),
            label: '时间表',
          ),
          NavigationDestination(
            selectedIcon: Icon(apple ? CupertinoIcons.heart_fill : Icons.favorite),
            icon: Icon(apple ? CupertinoIcons.heart : Icons.favorite_outlined),
            label: '追番',
          ),
          NavigationDestination(
            selectedIcon: Icon(apple ? CupertinoIcons.person_fill : Icons.settings),
            icon: Icon(apple ? CupertinoIcons.person : Icons.settings),
            label: '我的',
          ),
        ],
        selectedIndex: selectedIndex,
        onDestinationSelected: _selectDestination,
      ),
    );
  }

  Widget _sideMenu(BuildContext context, int selectedIndex) {
    final apple = usesAppleDesign(context);
    const borderRadius = BorderRadius.only(
      topLeft: _PaneAppBarShape.radius,
      bottomLeft: _PaneAppBarShape.radius,
    );
    if (apple) {
      final design = KazumiDesignTokens.of(context);
      return Scaffold(
        backgroundColor: design.groupedBackground,
        body: Row(
          children: [
            EmbeddedNativeControlArea(
              child: _AppleSideMenu(
                selectedIndex: selectedIndex,
                onDestinationSelected: _selectDestination,
              ),
            ),
            Expanded(child: _outlet(context, borderRadius: borderRadius)),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      body: Row(
        children: [
          EmbeddedNativeControlArea(
            child: NavigationRail(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              groupAlignment: 1,
              leading: FloatingActionButton(
                elevation: 0,
                heroTag: null,
                onPressed: () => context.pushNamed('/search/'),
                child: const Icon(Icons.search),
              ),
              labelType: NavigationRailLabelType.selected,
              destinations: <NavigationRailDestination>[
                const NavigationRailDestination(
                  selectedIcon: Icon(Icons.home),
                  icon: Icon(Icons.home_outlined),
                  label: Text('推荐'),
                ),
                const NavigationRailDestination(
                  selectedIcon: Icon(Icons.timeline),
                  icon: Icon(Icons.timeline_outlined),
                  label: Text('时间表'),
                ),
                const NavigationRailDestination(
                  selectedIcon: Icon(Icons.favorite),
                  icon: Icon(Icons.favorite_border),
                  label: Text('追番'),
                ),
                const NavigationRailDestination(
                  selectedIcon: Icon(Icons.settings),
                  icon: Icon(Icons.settings_outlined),
                  label: Text('我的'),
                ),
              ],
              selectedIndex: selectedIndex,
              onDestinationSelected: _selectDestination,
            ),
          ),
          Expanded(child: _outlet(context, borderRadius: borderRadius)),
        ],
      ),
    );
  }
}

class _AppleSideMenu extends StatelessWidget {
  const _AppleSideMenu({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _items = <({
    IconData icon,
    IconData selectedIcon,
    String label,
  })>[
    (
      icon: CupertinoIcons.house,
      selectedIcon: CupertinoIcons.house_fill,
      label: '推荐',
    ),
    (
      icon: CupertinoIcons.calendar,
      selectedIcon: CupertinoIcons.calendar,
      label: '时间表',
    ),
    (
      icon: CupertinoIcons.heart,
      selectedIcon: CupertinoIcons.heart_fill,
      label: '追番',
    ),
    (
      icon: CupertinoIcons.person,
      selectedIcon: CupertinoIcons.person_fill,
      label: '我的',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final design = KazumiDesignTokens.of(context);
    return ColoredBox(
      color: design.groupedBackground,
      child: SizedBox(
        width: 88,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              const SizedBox(height: 12),
              if (isLiquidGlassEnabled(context))
                LiquidGlassCapsuleButton(
                  tooltip: '搜索',
                  icon: CupertinoIcons.search,
                  width: 44,
                  height: 44,
                  iconSize: 18,
                  onPressed: () => context.pushNamed('/search/'),
                )
              else
                Tooltip(
                  message: '搜索',
                  child: IconButton(
                    onPressed: () => context.pushNamed('/search/'),
                    style: IconButton.styleFrom(
                      backgroundColor: design.cardBackground,
                      foregroundColor: design.label,
                      fixedSize: const Size.square(44),
                    ),
                    icon: const Icon(CupertinoIcons.search, size: 18),
                  ),
                ),
              const Spacer(),
              // iOS inset grouped sidebar: secondarySystemGroupedBackground
              // card inset from the rail edges with rounded 20 pt corners.
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: design.cardBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          _AppleSideDestination(
                            item: _items[i],
                            selected: i == selectedIndex,
                            onTap: () {
                              if (i != selectedIndex) {
                                KazumiHaptics.play(KazumiHaptic.selection);
                                onDestinationSelected(i);
                              }
                            },
                            colors: colors,
                            design: design,
                          ),
                      ],
                    ),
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

class _AppleSideDestination extends StatelessWidget {
  const _AppleSideDestination({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.colors,
    required this.design,
  });

  final ({IconData icon, IconData selectedIcon, String label}) item;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme colors;
  final KazumiDesignTokens design;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? colors.primary : design.secondaryLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: IosPressFeedback(
        onTap: onTap,
        includeSemantics: false,
        pressedScale: 0.98,
        pressedFillColor: design.fill,
        pressedBorderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? design.fill : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SizedBox(
              width: 60,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? item.selectedIcon : item.icon,
                      size: 22,
                      color: foreground,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: AppleTextStyles.caption2.copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: foreground,
                      ),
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

/// Keeps the pane corner rounded below an app bar that matches the rail.
class _PaneAppBarShape extends ShapeBorder {
  const _PaneAppBarShape();

  static const radius = Radius.circular(16);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..moveTo(rect.left, rect.top)
    ..lineTo(rect.right, rect.top)
    ..lineTo(rect.right, rect.bottom)
    ..lineTo(rect.left + radius.x, rect.bottom)
    ..arcToPoint(
      Offset(rect.left, rect.bottom + radius.y),
      radius: radius,
      clockwise: false,
    )
    ..close();

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}
