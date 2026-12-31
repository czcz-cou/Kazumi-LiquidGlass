# Kazumi — iOS 26/27 Native Liquid Glass Adaptation

> Personal private fork based on [Predidit/Kazumi](https://github.com/Predidit/Kazumi) (v2.5.2, GPL-3.0).
> Android, Windows, macOS, and Linux retain upstream Material 3 Expressive styling.

## Architecture (v2 — Native Platform Views + Flutter-Scene Glass Buttons)

`ios/Runner/AppDelegate.swift` bridges genuine iOS 26/27 UIKit Liquid Glass APIs via `FlutterPlatformView` (`UiKitView`) for **persistent** surfaces, while transient floating controls draw their glass inside Flutter's scene:

1. **Native Floating Tab Bar (`kazumi/native_tab_bar`)**:
   - Hosts a real UIKit `UITabBar` with native SF Symbols (`house.fill`, `calendar`, `heart.fill`, `person.fill`) inside a touch-passthrough container.
   - Leaves `standardAppearance` untouched on iOS 26+ so UIKit renders the authentic floating Liquid Glass capsule, real optical lens refraction, specular rim highlights, and interactive finger-drag magnifying liquid lens.
2. **Floating Glass Buttons (`LiquidGlassCapsuleButton`, Flutter scene — deliberate)**:
   - Renders the glass capsule (refraction gradient, specular rim, tint) with Flutter's scene `BackdropFilter` instead of a per-button `UiKitView`.
   - Rationale: one `UiKitView` per circular button (back, search, history, filter, sync, settings, scroll-to-top, `开始观看`) caused hybrid composition stalls during route transitions and bottom-sheet animations, because every platform view is re-composited as the page slides. The native `kazumi/native_glass_button` bridge and its `UIButton.Configuration.glass()` / `.prominentGlass()` platform view were therefore removed from `AppDelegate.swift`.
   - The Flutter button keeps a ≥ 44 pt hit area (even for the 40 pt visual circle), a single merged button semantics node, iOS press-scale feedback and single-line ellipsis with a bounded Dynamic Type scale.
   - Never place this button inside the player's live-video overlay; see the Impeller guardrail below.
3. **Native `UIGlassEffect` Backdrop Surfaces (`kazumi/native_glass_surface`)**:
   - Hosts `UIVisualEffectView` with `UIGlassEffect(style: .regular | .clear)` and `UICornerConfiguration` (`.capsule()` / `.corners(...)`) for modal bottom sheets (`adaptive_bottom_sheet.dart`) and floating selection toolbars (`floating_toolbar.dart`).
   - Follows UIKit's visibility lifecycle (`isEffectRenderable` + `CADisplayLink` + `willMove(toWindow: nil)`) and avoids animating ancestor `Opacity` from `0.0` so UIKit never skips installing `UIGlassEffect`. The sheet body is clipped to the same 32 pt top radius as the glass surface so scrolling content never squares off the corners.
4. **Soft Scroll-Edge Fade (`LiquidGlassBarBackground`)**:
   - Replaces flat frosted rectangles behind top bars with a soft transparent gradient fade matching iOS 26/27 `.scrollEdgeEffectStyle(.soft)` so circular glass buttons float cleanly above scrolling artwork.

## Design Review & Guardrails (`apple-design` HIG Audit)

- **Two-Layer Discipline (`liquid-glass.md › The two layers`)**: Liquid Glass is reserved exclusively for floating navigation and controls; anime poster grids, timeline cards, collection rows, and detail lists remain opaque content surfaces.
- **Color Budget (`liquid-glass.md › Color on glass`)**: Only the single primary CTA per view (`开始观看`) uses `.prominentGlass()` tinting; all chrome controls use neutral `.glass()`.
- **Accessibility Fallbacks (`accessibility.md`)**: High Contrast (`MediaQuery.highContrastOf`) falls back to opaque high-contrast surfaces; Reduce Motion (`MediaQuery.disableAnimationsOf`) removes spring/morph delays; all controls maintain ≥ 44 pt touch targets and semantics labels.
- **Impeller Video Safety Guardrail**: no `BackdropFilter`, `CupertinoActionSheet` or glass surface may be painted above the player's live video texture (`flutter/flutter#185506`, `Check failed: back_texture`). The player therefore uses `CollectButton(useGlass: false)` (plain white icon button) and `showVideoActionSheet` (`lib/bean/widget/video_action_sheet.dart`), an opaque blur-free bottom sheet for speed / aspect / more / timed-shutdown / screenshot / collect menus. `player_adjustment_hud.dart` likewise only paints opacity, never blur.

## Phase 2 — Deep iOS 26/27 Adaptation (Interaction, Motion, Haptics)

Phase 2 applies the `apple-design` skill (emilkowalski/skills) to how the app *feels* rather than how it looks: response on touch-down, spring physics instead of fixed durations, and a small UIKit haptic vocabulary. Every change is guarded by a platform check, so Android / desktop keep the Material 3 Expressive behaviour unchanged.

- **Apple springs (`lib/bean/widget/ios_motion.dart`)**: `IosSpring` describes motion with Apple's designer-facing pair — damping ratio and response (seconds) — instead of fixed durations: move `1.0 / 0.4` (critically damped repositioning), rotate `0.8 / 0.4`, sheet `0.8 / 0.3`, snappy `1.0 / 0.3` (small controls). `SpringSimulation` retargets from the current value and velocity, so motion stays interruptible.
- **Touch-down press feedback (`IosPressFeedback`)**: the iOS theme disables Material ink (`splashFactory: NoSplash`), so tappable surfaces dip to 97 % on touch-down (100 ms ease-out) and spring back with the `snappy` spring on lift or cancel. Applied to `BangumiCardV` in `lib/bean/card/bangumi_card.dart`; Reduce Motion snaps instead of animating.
- **Haptic vocabulary (`lib/utils/haptics.dart` + `com.predidit.kazumi/haptics` channel in `AppDelegate.swift`)**: drives UIKit's feedback generators (selection, light/medium/heavy impact, success/warning/error notification) on the same frame as the event that caused them; falls back to Flutter `HapticFeedback` on Android and is a no-op on desktop and in tests. Wired into `CollectButton` — success notification when a show is added, a light tick when it is removed.
- **Native controls & status bar**: `Switch.adaptive` in `lib/bean/settings/settings_list.dart` renders the native `UISwitch` on iOS; `lib/bean/appbar/sys_app_bar.dart` now sets `statusBarBrightness` (iOS) next to `statusBarIconBrightness` (Android) so forced light/dark themes keep status-bar contrast on iOS.
- **Sheet motion (`lib/bean/dialog/adaptive_bottom_sheet.dart`)**: iOS routes use the Apple sheet spring (`IosSpring.sheet`, 500 ms in / 400 ms out) and the entrance simulation uses the same spring; other platforms keep the M3 Expressive style.
- **Tests & CI**: `test/ios_motion_test.dart` covers the spring math (critical damping, slight overshoot for the sheet spring, equality) and the press feedback (press-down scale, spring back, Reduce Motion). The Liquid Glass workflow now also runs on `pull_request` to `main`; PR checks run analyze + tests only and skip the `xcode-27` IPA build.

## Phase 3 — Full-Surface iOS Adaptation (Every Control, Every Page)

Phase 3 audits the whole app surface (dialogs, sheets, menus, inputs, sliders, switches, list rows, icons, press feedback) and makes each interactive control feel native on iOS while Android / Windows / Linux stay on Material 3 Expressive. All branches are guarded by `usesAppleDesign(context)` / `KazumiDesignTokens.of(context).apple`.

- **Alert kit (`lib/bean/widget/ios_controls.dart`)**: `KazumiAlertDialog` + `KazumiAlertAction` render a `UIAlertController`-style card on Apple platforms (270 pt / 320 pt translucent card, centred 17 pt semibold title, 13 pt message, hairline separators, 44 pt tinted buttons, two actions side by side, three or more stacked, bold default and system-red destructive) and fall back to the Material `AlertDialog` elsewhere. The card is centred inside the route's full-screen constraints, lifts above the software keyboard (`AnimatedPadding` on `viewInsets`) so the modal barrier stays tappable, and is clipped with the same 28 pt superellipse shape as its surface. Every remaining `AlertDialog` in the app now goes through it (destructive confirm, exit confirmation, update prompt, remote cast, timed shutdown, alias dialog, captcha flow, rating review, collect sync/delete, image search, plugin rule dialogs, onboarding, player panels, super resolution ...).
- **Action menus**: option pickers that used the popup menu are native `showCupertinoModalPopup` + `CupertinoActionSheet` on Apple (sort/quality/ratio/speed menus, search sort, collect sort & status, history "more", screenshot management, source "more", scan filters, plugin catalog filters, acceleration mode, `FabMenu`), with `isDestructiveAction` for deletes and checkmarks for the active option.
- **Inputs & values**: `CupertinoTextField` / `CupertinoSearchTextField` on Apple for search fields, danmaku input, alias/captcha/time offset/skip time/plugin rule fields, sync/WebDAV/proxy forms; `CupertinoSlider` for settings sliders, danmaku offset and player controls; `Switch.adaptive` (native `UISwitch`) and tinted checkmarks for selection rows; `LoadingIndicator` (Cupertino spinner) for indeterminate progress.
- **Lists, rows & chrome**: settings pages reuse `SettingsSection` / `SettingsTile` / `SettingsSliderTile`; `CharacterCard` / `StaffCard` and several sheet rows render iOS list rows; shell tabs, search/sort/filter capsules, `collect` category strip and `timeline` pills adopt the iOS segmented look; toolbar actions use `CupertinoButton` text/glyph buttons or `LiquidGlassCapsuleButton` when Liquid Glass is on.
- **Feedback & semantics**: Material ink is disabled on iOS, so every custom tappable got either `KazumiDesignTokens.rowOverlay(context)` or `IosPressFeedback`, touch targets are ≥ 44 pt, `CupertinoIcons` replace Material glyphs where an equivalent exists, and `KazumiHaptics.selection/light` are wired into pickers and toggles (kept restrained).
- **Platform level**: `ios/Runner/Info.plist` now ships real `NSPhotoLibraryUsageDescription` / `NSPhotoLibraryAddUsageDescription` copy and `ITSAppUsesNonExemptEncryption = false` (export-compliance pre-answer); the theme adds pressed-overlay feedback for `TextButton` / `IconButton`, and iOS text selection/cursor colours use the system accent.
- **Tests & CI**: `test/ios_controls_test.dart` covers the alert kit on both Apple (card layout, action order, destructive colour, disabled state, rich content) and Material (AlertDialog + FilledButton/TextButton) paths; the workflow's `check` job runs `apple_design_test.dart`, `liquid_glass_test.dart`, `ios_motion_test.dart` and `ios_controls_test.dart` with `flutter analyze --no-fatal-infos --fatal-warnings`.

## Phase 4 — Code Review Remediation

A full-repository review (`6d88938..9ecda46`) surfaced three blocking issues and a set of cross-platform regressions; Phase 4 fixes them without reversing the platform split:

- **Alert dialog containment (C1)**: `KazumiAlertDialog` is centred, keyboard-avoiding and correctly clipped inside `KazumiDialog.show` / `showDialog`; the modal barrier dismisses again on Apple platforms; a widget test now opens it through `KazumiDialog.show` and asserts the card measures ≤ 320 pt.
- **No blur above video (C2)**: `CollectButton(useGlass: false)` on the player overlay, and `showVideoActionSheet` replaces every `CupertinoActionSheet` opened over live video (player menus, screenshot manager, collect picker) so no `BackdropFilter` sits on the video texture.
- **Liquid Glass button cleanup (C3)**: the Flutter-scene `LiquidGlassCapsuleButton` stays (see Architecture v2 §2); dead UIKit button bridge code is deleted; hit area, semantics and text overflow are fixed.
- **Cross-platform and lifecycle fixes**: single `InkWell` in `SplitListRow`, macOS no longer forced into `TargetPlatform.iOS`, WCAG-accessible accent foregrounds in the Apple theme, OLED override skipped on Apple, dynamic-colour preview restored, form fields opt out of autocorrect, idle tickers stopped on Cupertino spinners, plus the itemised H2–H6 fixes in the remediation commit.

## Key Files Changed
- `ios/Runner/AppDelegate.swift` — Native UIKit Platform View factories (`kazumi/native_tab_bar`, `kazumi/native_glass_surface`) and the prepared haptics bridge. The unused `kazumi/native_glass_button` UIKit button bridge was removed (see Architecture v2 §2).
- `lib/bean/widget/liquid_glass.dart` — Shared Flutter/UIKit Liquid Glass widgets, tokens, high-contrast/non-iOS fallbacks, `LiquidGlassScope`, and the Flutter-scene `LiquidGlassCapsuleButton` (44 pt hit area, single semantics node, ellipsis for long labels).
- `lib/bean/widget/video_action_sheet.dart` — Opaque, blur-free action sheet used for every menu opened above live video.
- `lib/pages/menu/menu.dart` — Native floating `UITabBar` with SF Symbols and `extendBody: true` on iOS portrait.
- `lib/bean/appbar/sys_app_bar.dart` — Soft scroll-edge top bar and circular native Liquid Glass back button (`chevron.backward`).
- `lib/pages/popular/popular_page.dart` — Soft scroll-edge `SliverAppBar`, circular native glass Search / History / Scroll-to-top buttons, and safe bottom scroll clearance.
- `lib/pages/info/info_page.dart` — Circular native glass back button and single tinted `.prominentGlass()` `开始观看` button.
- `lib/pages/collect/collect_page.dart`, `lib/pages/timeline/timeline_options.dart`, `lib/pages/my/my_page.dart` — Cohesive native `.glass()` toolbar actions across all four top-level tabs.
- `lib/bean/dialog/adaptive_bottom_sheet.dart` — Native `UIGlassEffect` modal bottom sheet surface (full-alpha slide entrance so UIKit renders optical glass cleanly) and Apple `36×5 pt` grabber.
- `lib/bean/widget/floating_toolbar.dart` — Capsule `UIGlassEffect` surface for floating selection/tab toolbars.
- `test/liquid_glass_test.dart` — Unit & widget tests for `LiquidGlassScope`, `LiquidGlassSurface`, `LiquidGlassTabBar`, `LiquidGlassCapsuleButton`, and `LiquidGlassBarBackground`.
- `.github/workflows/ios-liquid-glass.yml` — GitHub Actions CI (`flutter analyze`, `flutter test`, `xcode-27` unsigned `.ipa` build & private Release upload).
- `lib/bean/widget/ios_motion.dart` — Phase 2: `IosSpring` tokens/curves and `IosPressFeedback` press-down scale.
- `lib/utils/haptics.dart` — Phase 2: `KazumiHaptics` (UIKit feedback vocabulary over `com.predidit.kazumi/haptics`).
- `test/ios_motion_test.dart` — Phase 2: spring math and press-feedback widget tests.
- `lib/bean/widget/ios_controls.dart` — Phase 3: `KazumiAlertDialog` / `KazumiAlertAction` iOS alert kit.
- `lib/utils/apple_design.dart` — Phase 3: pressed overlay for `TextButton` / `IconButton`, iOS text-selection theme.
- `lib/bean/dialog/*`, `lib/pages/*`, `lib/bean/widget/*`, `lib/bean/card/*`, `lib/bean/settings/*`, `lib/services/player/*`, `lib/services/update/*` — Phase 3: per-surface iOS branches (dialogs, action sheets, inputs, sliders, switches, rows, icons, press feedback, haptics).
- `ios/Runner/Info.plist` — Phase 3: photo-library usage descriptions and `ITSAppUsesNonExemptEncryption`.
- `test/ios_controls_test.dart` — Phase 3: alert kit widget tests.

## Typography on Apple Platforms
Apple builds always use native **SF Pro / PingFang SC** through the Apple text theme (`lib/utils/apple_design.dart`); the MI Sans override only exists on Material platforms, so there is no system-font switch in the iOS appearance page.
