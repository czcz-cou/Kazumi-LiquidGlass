# Kazumi — iOS 26/27 Native Liquid Glass Adaptation

> Personal private fork based on [Predidit/Kazumi](https://github.com/Predidit/Kazumi) (v2.5.2, GPL-3.0).
> Android, Windows, macOS, and Linux retain upstream Material 3 Expressive styling.

## Architecture (v2 — Real Native Apple UIKit Platform Views)

Instead of approximating Liquid Glass with flat Flutter `BackdropFilter` blur, v2 bridges genuine iOS 26/27 UIKit Liquid Glass APIs in `ios/Runner/AppDelegate.swift` via `FlutterPlatformView` (`UiKitView`):

1. **Native Floating Tab Bar (`kazumi/native_tab_bar`)**:
   - Hosts a real UIKit `UITabBar` with native SF Symbols (`house.fill`, `calendar`, `heart.fill`, `person.fill`) inside a touch-passthrough container.
   - Leaves `standardAppearance` untouched on iOS 26+ so UIKit renders the authentic floating Liquid Glass capsule, real optical lens refraction, specular rim highlights, and interactive finger-drag magnifying liquid lens.
2. **Native Glass Buttons (`kazumi/native_glass_button`)**:
   - Hosts real UIKit `UIButton` instances using `UIButton.Configuration.glass()` (monochrome navigation & toolbar chrome: back, search, history, filter, sync, settings, scroll-to-top) and `UIButton.Configuration.prominentGlass()` tinted via `button.tintColor` (the single primary `开始观看` CTA on `InfoPage`).
3. **Native `UIGlassEffect` Backdrop Surfaces (`kazumi/native_glass_surface`)**:
   - Hosts `UIVisualEffectView` with `UIGlassEffect(style: .regular | .clear)` and `UICornerConfiguration` (`.capsule()` / `.corners(...)`) for modal bottom sheets (`adaptive_bottom_sheet.dart`) and floating selection toolbars (`floating_toolbar.dart`).
   - Follows UIKit's visibility lifecycle (`isEffectRenderable` + `CADisplayLink` + `willMove(toWindow: nil)`) and avoids animating ancestor `Opacity` from `0.0` so UIKit never skips installing `UIGlassEffect`.
4. **Soft Scroll-Edge Fade (`LiquidGlassBarBackground`)**:
   - Replaces flat frosted rectangles behind top bars with a soft transparent gradient fade matching iOS 26/27 `.scrollEdgeEffectStyle(.soft)` so circular native glass buttons float cleanly above scrolling artwork.

## Design Review & Guardrails (`apple-design` HIG Audit)

- **Two-Layer Discipline (`liquid-glass.md › The two layers`)**: Liquid Glass is reserved exclusively for floating navigation and controls; anime poster grids, timeline cards, collection rows, and detail lists remain opaque content surfaces.
- **Color Budget (`liquid-glass.md › Color on glass`)**: Only the single primary CTA per view (`开始观看`) uses `.prominentGlass()` tinting; all chrome controls use neutral `.glass()`.
- **Accessibility Fallbacks (`accessibility.md`)**: High Contrast (`MediaQuery.highContrastOf`) falls back to opaque high-contrast surfaces; Reduce Motion (`MediaQuery.disableAnimationsOf`) removes spring/morph delays; all controls maintain ≥ 44 pt touch targets and semantics labels.
- **Impeller Video Safety Guardrail**: `lib/pages/player/player_adjustment_hud.dart` deliberately avoids `BackdropFilter` and `UiKitView` glass overlays over live video output (`flutter/flutter#185506`).

## Key Files Changed
- `ios/Runner/AppDelegate.swift` — Native UIKit Platform View factories (`kazumi/native_tab_bar`, `kazumi/native_glass_button`, `kazumi/native_glass_surface`).
- `lib/bean/widget/liquid_glass.dart` — Shared Flutter/UIKit Liquid Glass widgets, tokens, high-contrast/non-iOS fallbacks, and `LiquidGlassScope`.
- `lib/pages/menu/menu.dart` — Native floating `UITabBar` with SF Symbols and `extendBody: true` on iOS portrait.
- `lib/bean/appbar/sys_app_bar.dart` — Soft scroll-edge top bar and circular native Liquid Glass back button (`chevron.backward`).
- `lib/pages/popular/popular_page.dart` — Soft scroll-edge `SliverAppBar`, circular native glass Search / History / Scroll-to-top buttons, and safe bottom scroll clearance.
- `lib/pages/info/info_page.dart` — Circular native glass back button and single tinted `.prominentGlass()` `开始观看` button.
- `lib/pages/collect/collect_page.dart`, `lib/pages/timeline/timeline_options.dart`, `lib/pages/my/my_page.dart` — Cohesive native `.glass()` toolbar actions across all four top-level tabs.
- `lib/bean/dialog/adaptive_bottom_sheet.dart` — Native `UIGlassEffect` modal bottom sheet surface (full-alpha slide entrance so UIKit renders optical glass cleanly) and Apple `36×5 pt` grabber.
- `lib/bean/widget/floating_toolbar.dart` — Capsule `UIGlassEffect` surface for floating selection/tab toolbars.
- `test/liquid_glass_test.dart` — Unit & widget tests for `LiquidGlassScope`, `LiquidGlassSurface`, `LiquidGlassTabBar`, `LiquidGlassCapsuleButton`, and `LiquidGlassBarBackground`.
- `.github/workflows/ios-liquid-glass.yml` — GitHub Actions CI (`flutter analyze`, `flutter test`, `xcode-27` unsigned `.ipa` build & private Release upload).

## Tip for iOS 27 Typography
In the app, open **我的 → 外观 → 使用系统字体** to switch from MI Sans to native **SF Pro / PingFang SC** for best harmony with iOS 27 Liquid Glass.
