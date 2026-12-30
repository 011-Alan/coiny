import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../theme/app_spacing.dart';

/// Categorizes viewport widths for adaptive phone, tablet, and desktop layouts.
enum ViewportSizeClass {
  compact,
  medium,
  expanded,
}

ViewportSizeClass viewportSizeClassForWidth(double width) {
  if (width >= AppConstants.expandedBreakpoint) {
    return ViewportSizeClass.expanded;
  }
  if (width >= AppConstants.compactBreakpoint) {
    return ViewportSizeClass.medium;
  }
  return ViewportSizeClass.compact;
}

/// Shared responsive, scrollable, keyboard-friendly scaffold wrapper.
///
/// Prevents overflow across small phones, landscape orientations, large text
/// scales, tablets, and resizable Windows desktop windows, while constraining
/// line lengths and centering content on wide screens.
class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.maxContentWidth = AppConstants.narrowContentMaxWidth,
    this.centerVertically = false,
    this.enableEscapeToPop = false,
    this.shortcuts,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final double maxContentWidth;
  final bool centerVertically;
  final bool enableEscapeToPop;
  final Map<ShortcutActivator, VoidCallback>? shortcuts;

  @override
  Widget build(BuildContext context) {
    Widget scaffold = Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
                  constraints.maxWidth >= AppConstants.compactBreakpoint
                      ? AppSpacing.xl
                      : AppSpacing.md;

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - AppSpacing.lg * 2)
                        .clamp(0.0, double.infinity),
                  ),
                  child: Align(
                    alignment: centerVertically
                        ? Alignment.center
                        : Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxContentWidth),
                      child: body,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final bindings = <ShortcutActivator, VoidCallback>{
      if (enableEscapeToPop)
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).maybePop();
        },
      ...?shortcuts,
    };

    if (bindings.isNotEmpty) {
      scaffold = CallbackShortcuts(
        bindings: bindings,
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          child: scaffold,
        ),
      );
    }

    return scaffold;
  }
}
