import 'package:flutter/material.dart';
import 'package:flutter/painting.dart' show RoundedSuperellipseBorder;

import 'package:kazumi/utils/apple_design.dart';

const double tonalCardRadius = 16;

class TonalCard extends StatelessWidget {
  const TonalCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final design = KazumiDesignTokens.of(context);
    if (design.apple) {
      return Material(
        color: design.cardBackground,
        animationDuration: Duration.zero,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(design.cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      );
    }
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(tonalCardRadius),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}
