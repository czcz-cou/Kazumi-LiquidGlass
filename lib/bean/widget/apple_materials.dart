import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'package:kazumi/utils/apple_design.dart';
import 'package:kazumi/utils/system_accessibility.dart';

/// Metrics for Apple's standard (non-Liquid-Glass) materials.
///
/// Used by modal surfaces such as alerts: `regular` thickness is a blurred
/// backdrop with a semantic grouped fill on top. Content cards never use
/// Liquid Glass; these standard materials are the HIG-approved fallback.
abstract final class AppleMaterialTokens {
  /// Backdrop blur radius for the regular standard material.
  static const double regularBlurSigma = 24.0;

  /// Opacity of the semantic fill over the blurred backdrop.
  static const double regularFillAlpha = 0.82;

  /// 1.25 pt separator outline in Increase Contrast mode.
  static const double highContrastBorderWidth = 1.25;

  /// Soft elevation shadow (light / dark alpha). Removed for Reduced
  /// Transparency and Increase Contrast.
  static const double shadowAlphaLight = 0.14;
  static const double shadowAlphaDark = 0.32;
  static const double shadowBlurRadius = 24.0;
  static const double shadowOffsetY = 10.0;
}

/// Apple standard-material surface: a `BackdropFilter` blur with a translucent
/// semantic grouped fill and an optional soft shadow.
///
/// Degrades to a fully opaque [AppleColorSet.secondarySystemGroupedBackground]
/// with no blur and no shadow when Reduce Transparency or Increase Contrast is
/// enabled; Increase Contrast adds a 1.25 pt separator outline.
///
/// Never place this over live video output (Impeller can abort when a
/// `BackdropFilter` is composited above a video texture). The player action
/// sheet uses its own opaque, blur-free surface instead.
class AppleMaterialSurface extends StatelessWidget {
  const AppleMaterialSurface({
    super.key,
    required this.child,
    this.borderRadius,
    this.superellipse = false,
    this.blurSigma = AppleMaterialTokens.regularBlurSigma,
    this.fillAlpha = AppleMaterialTokens.regularFillAlpha,
    this.shadow = true,
    this.allowBlur = true,
  });

  final Widget child;

  /// Corner radius. Defaults to 16.
  final BorderRadius? borderRadius;

  /// Use iOS's continuous superellipse corners (alerts, action groups).
  final bool superellipse;

  final double blurSigma;
  final double fillAlpha;

  /// Soft elevation shadow on the standard (non-reduced) path.
  final bool shadow;

  /// Set to false above live video output (Impeller can abort when a
  /// `BackdropFilter` is composited over a video texture). The surface then
  /// falls back to the opaque grouped fill with no blur and no shadow, just
  /// like the Reduce Transparency / Increase Contrast path.
  final bool allowBlur;

  /// True when the system asks for an opaque, blur-free surface.
  static bool prefersOpaque(BuildContext context) =>
      SystemAccessibilityScope.reduceTransparencyOf(context) ||
      MediaQuery.highContrastOf(context);

  @override
  Widget build(BuildContext context) {
    final palette = KazumiDesignTokens.of(context).palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final opaque = !allowBlur || prefersOpaque(context);
    final radius = borderRadius ?? BorderRadius.circular(16);
    final side = highContrast
        ? BorderSide(
            color: palette.separator,
            width: AppleMaterialTokens.highContrastBorderWidth,
          )
        : BorderSide.none;
    final ShapeBorder shape = superellipse
        ? RoundedSuperellipseBorder(borderRadius: radius, side: side)
        : RoundedRectangleBorder(borderRadius: radius, side: side);
    final fill = opaque
        ? palette.secondarySystemGroupedBackground
        : palette.secondarySystemGroupedBackground.withValues(alpha: fillAlpha);

    final material = Material(
      color: fill,
      elevation: 0,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: child,
    );

    Widget surface = material;
    if (!opaque) {
      surface = ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: surface,
        ),
      );
    }

    if (!opaque && shadow) {
      surface = DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: dark
                    ? AppleMaterialTokens.shadowAlphaDark
                    : AppleMaterialTokens.shadowAlphaLight,
              ),
              blurRadius: AppleMaterialTokens.shadowBlurRadius,
              offset: const Offset(0, AppleMaterialTokens.shadowOffsetY),
            ),
          ],
        ),
        child: surface,
      );
    }

    return surface;
  }
}
