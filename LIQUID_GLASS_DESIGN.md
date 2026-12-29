# Kazumi — iOS 27 Liquid Glass Adaptation

> Personal private fork based on [Predidit/Kazumi](https://github.com/Predidit/Kazumi) (v2.5.2, GPL-3.0).
> Android, Windows, macOS, and Linux retain upstream Material 3 Expressive styling.

## Design Review & Architecture Notes (`apple-design` HIG Audit)

### Two-Layer Discipline (`liquid-glass.md › The two layers`)
- **Functional layer (Liquid Glass)**: floating bottom capsule tab bar (`LiquidGlassTabBar`), top navigation bars (`SysAppBar` / `PopularPage` `SliverAppBar`), floating selection toolbars (`SelectionToolbar` / `FloatingToolbarTabs`), modal bottom sheets (`adaptive_bottom_sheet.dart`), and floating primary/utility capsule buttons (`开始观看`, scroll-to-top).
- **Content layer (No Glass)**: anime poster cards, timeline rows, collection tiles, comments, and backgrounds stay opaque or use standard surfaces so artwork stays crisp and hierarchy stays clear.

### Variant & Color Budget (`liquid-glass.md › Which variant`, `Color on glass`)
- **`regular`**: Backdrop blur `σ = 26`, saturation boost `1.32×`, adaptive fill (light white 72% / dark `#1C1C1E` 68%), top specular sheen, `0.75 pt` hairline border.
- **`clear`**: Backdrop blur `σ = 14`, lower fill alpha with optional `35%` dark dimming scrim (`dimBrightBackground: true`) for bright media overlays.
- **Color restraint**: Only the single primary CTA per view (`开始观看` on `InfoPage`) uses a tinted prominent Liquid Glass capsule; chrome buttons and unselected tab items remain monochrome.

### Accessibility Fallbacks (`accessibility.md`, `liquid-glass.md › Review checklist`)
- **High Contrast / Reduce Transparency fallback**: When `MediaQuery.highContrastOf(context)` is enabled, `LiquidGlassSurface` skips `BackdropFilter` and falls back to an opaque `surfaceContainerHigh` surface with a stronger `1.25 pt` border. *(Flutter does not expose iOS Reduce Transparency directly.)*
- **Reduce Motion**: `LiquidGlassTabBar` drops capsule morph/scale animation durations to `Duration.zero` when `MediaQuery.disableAnimationsOf(context)` is enabled.
- **Touch targets**: Minimum `44×44 pt` hit targets on all floating controls and tab slots, with `Semantics` labels/selection states and subtle haptic feedback.

### Known Impeller Video Safety Guardrail
- `lib/pages/player/player_adjustment_hud.dart` intentionally avoids `BackdropFilter`/`ImageFilter.blur` over live video output because of `flutter/flutter#185506` (Impeller native abort with HUD `saveLayer`s over video). This adaptation preserves that guardrail unchanged.

### Key Files Changed
- `lib/bean/widget/liquid_glass.dart` — Shared Liquid Glass tokens, `LiquidGlassSurface`, `LiquidGlassTabBar`, `LiquidGlassCapsuleButton`, `LiquidGlassBarBackground`, `LiquidGlassScope`.
- `lib/pages/menu/menu.dart` — Floating Liquid Glass capsule tab bar with `extendBody: true` on iOS portrait so posters scroll cleanly behind the bar.
- `lib/bean/appbar/sys_app_bar.dart` — Translucent Liquid Glass app bar backdrop and iOS chevron back button.
- `lib/pages/popular/popular_page.dart` — Glass `SliverAppBar` backdrop, bottom scroll clearance, and circular Liquid Glass scroll-to-top button.
- `lib/pages/info/info_page.dart` — iOS chevron back button and single prominent tinted Liquid Glass `开始观看` capsule button.
- `lib/pages/timeline/timeline_page.dart` — Extends timeline list behind floating glass tab bar on iOS portrait with safe bottom padding.
- `lib/pages/my/my_compact_view.dart` — Safe bottom scroll clearance beneath the floating tab bar.
- `lib/bean/dialog/adaptive_bottom_sheet.dart` — Regular Liquid Glass sheet surface and Apple-standard `36×5 pt` grabber on iOS.
- `lib/bean/widget/floating_toolbar.dart` — Shared Liquid Glass surface for floating selection toolbars on iOS.
- `lib/bean/settings/theme_provider.dart` — Disables Material ink splash ripples on iOS and clears `AppBar` surface tint.
- `test/liquid_glass_test.dart` — Widget tests for high-contrast fallback, clear dimming scrim, tab semantics/interaction, and reduced-motion behavior.
- `.github/workflows/ios-liquid-glass.yml` — Manual (`workflow_dispatch`) and `lg-*` tag workflow to analyze, test, and build an unsigned iOS `.ipa`.

## Tip for iOS 27 Typography
In the app, open **我的 → 外观 → 使用系统字体** to switch from MI Sans to native **SF Pro / PingFang SC** for best harmony with iOS 27 Liquid Glass.

## Building an Unsigned IPA
Trigger **Actions → iOS Liquid Glass Build → Run workflow** (or push a tag like `lg-2.5.2-1`). Note that GitHub Actions macOS runners consume minutes at a `10×` multiplier on private repositories.
