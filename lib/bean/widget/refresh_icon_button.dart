import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/utils/apple_design.dart';

/// Tonal refresh button that turns into a [LoadingIndicator] while loading.
class RefreshIconButton extends StatelessWidget {
  const RefreshIconButton({
    super.key,
    required this.loading,
    required this.onPressed,
    required this.tooltip,
    required this.loadingLabel,
  });

  final bool loading;
  final VoidCallback onPressed;
  final String tooltip;
  final String loadingLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final design = KazumiDesignTokens.of(context);
    return IconButton.filledTonal(
      tooltip: loading ? loadingLabel : tooltip,
      onPressed: loading ? null : onPressed,
      style: IconButton.styleFrom(
        minimumSize: Size.square(design.apple ? 44 : 40),
        backgroundColor:
            design.apple ? design.secondaryFill : colors.surfaceContainer,
        disabledBackgroundColor:
            design.apple ? design.secondaryFill : colors.surfaceContainer,
        foregroundColor:
            design.apple ? colors.onSurface : colors.onSurfaceVariant,
        disabledForegroundColor: colors.primary,
      ),
      icon: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        child: loading
            ? LoadingIndicator(
                key: const ValueKey('loading'),
                size: 18,
                color: colors.primary,
                semanticsLabel: loadingLabel,
              )
            : Icon(
                design.apple ? CupertinoIcons.arrow_clockwise : Icons.refresh_rounded,
                key: const ValueKey('refresh'),
                size: 20,
              ),
      ),
    );
  }
}
