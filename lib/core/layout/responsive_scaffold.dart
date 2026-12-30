import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../accessibility/accessibility_controller.dart';
import '../accessibility/reading_assistant_bar.dart';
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
/// and interface scales, tablets, and resizable Windows desktop windows, while
/// automatically hosting the optional [ReadingAssistantBar] when enabled.
class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.maxContentWidth = AppConstants.narrowContentMaxWidth,
    this.centerVertically = false,
    this.enableEscapeToPop = false,
    this.shortcuts,
    this.pageReadAloudText,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final double maxContentWidth;
  final bool centerVertically;
  final bool enableEscapeToPop;
  final Map<ShortcutActivator, VoidCallback>? shortcuts;
  final String? pageReadAloudText;

  @override
  Widget build(BuildContext context) {
    final settings = AccessibilityScope.maybeOf(context)?.settings;
    final showReadingBar =
        (settings?.readingAssistantEnabled ?? false) &&
        pageReadAloudText != null &&
        pageReadAloudText!.trim().isNotEmpty;
    final spacingScale = settings?.effectiveSpacingScale ?? 1.0;

    final mediaSize = MediaQuery.of(context).size;
    final pinReadingBar =
        showReadingBar &&
        mediaSize.height >= 700 &&
        (settings?.textScaleFactor ?? 1.0) <= 1.2;

    Widget contentArea = LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding =
            constraints.maxWidth >= AppConstants.compactBreakpoint
            ? AppSpacing.xl
            : AppSpacing.md;
        final verticalPadding = (AppSpacing.lg * spacingScale).clamp(
          AppSpacing.md,
          40.0,
        );

        final scrollableChild = (showReadingBar && !pinReadingBar)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ReadingAssistantBar(pageReadAloudText: pageReadAloudText!),
                  SizedBox(height: AppSpacing.md * spacingScale),
                  body,
                ],
              )
            : body;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - verticalPadding * 2).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Align(
              alignment: centerVertically
                  ? Alignment.center
                  : Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: scrollableChild,
              ),
            ),
          ),
        );
      },
    );

    if (pinReadingBar) {
      contentArea = Column(
        children: [
          ReadingAssistantBar(pageReadAloudText: pageReadAloudText!),
          Expanded(child: contentArea),
        ],
      );
    }

    Widget scaffold = Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: contentArea,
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
