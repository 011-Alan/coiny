import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/accessibility/accessible_interactive.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/layout/responsive_scaffold.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';
import '../../../core/widgets/pastel_tile_card.dart';
import '../models/student_profile.dart';
import '../state/student_device_sync_service.dart';
import '../state/student_session_controller.dart';
import '../widgets/student_avatar.dart';

/// Student profile selection screen featuring a horizontal, button-driven
/// paginated layout so profile cards always stay large and accessible.
class StudentProfileSelectionScreen extends StatefulWidget {
  const StudentProfileSelectionScreen({super.key});

  @override
  State<StudentProfileSelectionScreen> createState() =>
      _StudentProfileSelectionScreenState();
}

class _StudentProfileSelectionScreenState
    extends State<StudentProfileSelectionScreen> {
  int _currentPage = 0;
  int _lastTotalPages = 1;

  int _profilesPerPageForWidth(double maxWidth, {required bool simplified}) {
    if (simplified) {
      return maxWidth >= 720 ? 2 : 1;
    }
    if (maxWidth >= 820) return 3;
    if (maxWidth >= 520) return 2;
    return 1;
  }

  void _goToPage(int targetPage, int totalPages) {
    final clamped = targetPage.clamp(0, totalPages - 1);
    if (clamped == _currentPage) return;
    AccessibilityScope.of(context).playClickSound();
    setState(() {
      _currentPage = clamped;
    });
  }

  void _selectProfile(StudentProfile profile) {
    StudentSessionScope.of(context).selectStudent(profile);
    Navigator.of(context).pushNamed(AppRoutes.studentHome);
  }

  void _openAddAccount() {
    AccessibilityScope.of(context).playClickSound();
    Navigator.of(context).pushNamed(AppRoutes.addAccount);
  }

  void _handleBack() {
    AccessibilityScope.of(context).playClickSound();
    StudentSessionScope.of(context).clearSelection();
    Navigator.of(context).maybePop();
  }

  Future<void> _openDevicePairingDialog() async {
    final auth = AuthScope.maybeOf(context);
    if (auth == null) return;
    final syncController = StudentDeviceSyncController(
      apiClient: auth.apiClient,
    );
    await syncController.loadLocalPairing();
    if (!mounted) {
      syncController.dispose();
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _StudentDevicePairingDialog(controller: syncController),
    );
    syncController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accessibility = AccessibilityScope.of(context);
    final settings = accessibility.settings;
    final strings = accessibility.strings;
    final session = StudentSessionScope.of(context);
    final profiles = session.profiles;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final highContrast = settings.highContrast;

    return ResponsiveScaffold(
      maxContentWidth: AppConstants.wideContentMaxWidth,
      centerVertically: true,
      enableEscapeToPop: true,
      pageReadAloudText:
          '${strings.whosLearningTodayHeading} ${strings.selectProfileSubtitle}',
      shortcuts: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (_currentPage > 0) {
            _goToPage(_currentPage - 1, _lastTotalPages);
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (_currentPage < _lastTotalPages - 1) {
            _goToPage(_currentPage + 1, _lastTotalPages);
          }
        },
      },
      appBar: AppBar(
        leading: Semantics(
          button: true,
          label: strings.backButtonLabel,
          hint: strings.backButtonHint,
          excludeSemantics: true,
          child: IconButton(
            tooltip: strings.backButtonLabel,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _handleBack,
          ),
        ),
        title: Semantics(
          header: true,
          child: Text(strings.studentProfilesTitle),
        ),
        actions: [
          IconButton(
            key: const Key('pair_school_device_button'),
            tooltip: 'Pair or sync school device',
            icon: const Icon(Icons.phonelink_lock_rounded),
            onPressed: _openDevicePairingDialog,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final perPage = _profilesPerPageForWidth(
            constraints.maxWidth,
            simplified: settings.simplifiedInterface,
          );
          final gapMd = AppSpacing.md * settings.effectiveSpacingScale;
          final totalPages = profiles.isEmpty
              ? 1
              : (profiles.length / perPage).ceil();
          _lastTotalPages = totalPages;
          final safePage = _currentPage.clamp(0, totalPages - 1);
          final startIndex = safePage * perPage;
          final endIndex = (startIndex + perPage).clamp(0, profiles.length);
          final visibleProfiles = profiles.sublist(startIndex, endIndex);
          final hasPrevious = safePage > 0;
          final hasNext = safePage < totalPages - 1;
          final placeNavSides = constraints.maxWidth >= 720;

          final prevButton = _CarouselNavButton(
            buttonKey: const Key('profiles_prev_button'),
            icon: Icons.chevron_left_rounded,
            label: strings.previousProfilesLabel,
            semanticHint: strings.previousProfilesHint,
            enabled: hasPrevious,
            scanOrder: 1.0,
            compactIconOnly: placeNavSides,
            onPressed: () => _goToPage(safePage - 1, totalPages),
          );

          final nextButton = _CarouselNavButton(
            buttonKey: const Key('profiles_next_button'),
            icon: Icons.chevron_right_rounded,
            label: strings.nextProfilesLabel,
            semanticHint: strings.nextProfilesHint,
            enabled: hasNext,
            scanOrder: 3.0,
            compactIconOnly: placeNavSides,
            iconTrailing: true,
            onPressed: () => _goToPage(safePage + 1, totalPages),
          );

          final cardsGroup = AnimatedSwitcher(
            duration: settings.animationDuration,
            child: IntrinsicHeight(
              key: ValueKey<String>('profile_page_${safePage}_$perPage'),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < visibleProfiles.length; i++) ...[
                    if (i > 0) SizedBox(width: gapMd),
                    Expanded(
                      child: PastelTileCard(
                        key: Key('profile_card_${visibleProfiles[i].id}'),
                        speechId: 'profile.${visibleProfiles[i].id}',
                        centered: true,
                        minHeight: 208,
                        title: visibleProfiles[i].name,
                        badgeText: settings.simplifiedInterface
                            ? null
                            : visibleProfiles[i].initials,
                        swatch: visibleProfiles[i].swatch,
                        leading: StudentAvatar(
                          profile: visibleProfiles[i],
                          size: 84 * settings.iconSizeScale,
                        ),
                        semanticLabel: visibleProfiles[i].name,
                        semanticHint: strings.selectStudentHint(
                          visibleProfiles[i].name,
                        ),
                        scanOrder: 2.0 + i * 0.1,
                        onPressed: () => _selectProfile(visibleProfiles[i]),
                      ),
                    ),
                  ],
                  // Keep card width consistent on the final partial page.
                  for (
                    int pad = visibleProfiles.length;
                    pad < perPage;
                    pad++
                  ) ...[
                    SizedBox(width: gapMd),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                // Header with Coiny mascot and "Who's learning today?"
                Column(
                  children: [
                    const CoinyMascot(
                      key: Key('profiles_coiny_mascot'),
                      size: CoinyMascotSize.small,
                      showFrame: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Semantics(
                      header: true,
                      child: Text(
                        strings.whosLearningTodayHeading,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Text(
                        strings.selectProfileSubtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.xl),

                // Horizontal paginated profile cards + navigation buttons
                if (placeNavSides)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      prevButton,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: cardsGroup),
                      const SizedBox(width: AppSpacing.md),
                      nextButton,
                    ],
                  )
                else ...[
                  cardsGroup,
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(child: prevButton),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: nextButton),
                    ],
                  ),
                ],

                const SizedBox(height: AppSpacing.lg),

                // Page / range status indicator + accessible page dots
                Semantics(
                  liveRegion: true,
                  child: Column(
                    children: [
                      Text(
                        strings.profileRangeStatus(
                          start: profiles.isEmpty ? 0 : startIndex + 1,
                          end: endIndex,
                          total: profiles.length,
                          currentPage: safePage + 1,
                          totalPages: totalPages,
                        ),
                        key: const Key('profiles_page_status'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (totalPages > 1) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (int p = 0; p < totalPages; p++)
                              AnimatedContainer(
                                duration: settings.animationDuration,
                                width: p == safePage ? 28 : 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: p == safePage
                                      ? (highContrast
                                            ? colorScheme.primary
                                            : AppColors.deepGold)
                                      : colorScheme.outline,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusPill,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Clearly visible "Add another account" option
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(4.0),
                      child: SpeakOnFocusOrHover(
                        elementId: 'profiles.add_account',
                        spokenLabel: strings.addAnotherAccountLabel,
                        child: Semantics(
                          button: true,
                          label: strings.addAnotherAccountLabel,
                          hint: strings.addAnotherAccountHint,
                          excludeSemantics: true,
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: const Key('add_another_account_button'),
                              onPressed: _openAddAccount,
                              icon: Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 24 * settings.iconSizeScale,
                              ),
                              label: Text(strings.addAnotherAccountLabel),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
        },
      ),
    );
  }
}

class _CarouselNavButton extends StatelessWidget {
  const _CarouselNavButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.semanticHint,
    required this.enabled,
    required this.scanOrder,
    required this.compactIconOnly,
    required this.onPressed,
    this.iconTrailing = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final String semanticHint;
  final bool enabled;
  final double scanOrder;
  final bool compactIconOnly;
  final bool iconTrailing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final settings = AccessibilityScope.of(context).settings;

    return FocusTraversalOrder(
      order: NumericFocusOrder(scanOrder),
      child: SpeakOnFocusOrHover(
        elementId: 'profiles.nav.$label',
        spokenLabel: label,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: label,
          hint: semanticHint,
          excludeSemantics: true,
          child: Tooltip(
          message: label,
          child: OutlinedButton(
            key: buttonKey,
            onPressed: enabled ? onPressed : null,
            style: ButtonStyle(
              minimumSize: WidgetStatePropertyAll<Size>(
                compactIconOnly
                    ? const Size(64, 64)
                    : const Size(
                        AppSpacing.minTouchTarget,
                        AppSpacing.minTouchTarget,
                      ),
              ),
              padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                compactIconOnly
                    ? const EdgeInsets.all(AppSpacing.md)
                    : const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.md,
                      ),
              ),
              splashFactory: settings.reducedMotion
                  ? NoSplash.splashFactory
                  : InkRipple.splashFactory,
            ),
            child: compactIconOnly
                ? Icon(icon, size: 32)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!iconTrailing) ...[
                        Icon(icon, size: 24),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (iconTrailing) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Icon(icon, size: 24),
                      ],
                    ],
                  ),
          ),
        ),
        ),
      ),
    );
  }
}

class _StudentDevicePairingDialog extends StatefulWidget {
  const _StudentDevicePairingDialog({required this.controller});

  final StudentDeviceSyncController controller;

  @override
  State<_StudentDevicePairingDialog> createState() =>
      _StudentDevicePairingDialogState();
}

class _StudentDevicePairingDialogState
    extends State<_StudentDevicePairingDialog> {
  final TextEditingController _tokenCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _pair() async {
    setState(() => _error = null);
    try {
      await widget.controller.pairDevice(deviceToken: _tokenCtrl.text.trim());
      _tokenCtrl.clear();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final paired = widget.controller.pairedRecord;
        final busy = widget.controller.isBusy;
        return AlertDialog(
          title: const Text('School Device Pairing & Sync'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (paired != null) ...[
                  Text(
                    'Paired Student: ${paired.displayName} (${paired.learningGrade})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    paired.pendingSync
                        ? 'Status: Local progress waiting to sync when online.'
                        : 'Status: Synced with institution.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      FilledButton.tonalIcon(
                        key: const Key('student_device_sync_now_button'),
                        onPressed: busy ? null : widget.controller.syncNow,
                        icon: const Icon(Icons.sync_rounded, size: 18),
                        label: const Text('Sync Now'),
                      ),
                      OutlinedButton(
                        key: const Key('student_device_unpair_button'),
                        onPressed: busy ? null : widget.controller.unpairDevice,
                        child: const Text('Unpair'),
                      ),
                    ],
                  ),
                ] else ...[
                  const Text(
                    'Students learn offline without passwords. Teachers or Institution Administrators can paste a one-time device token here to enable secure progress sync.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    key: const Key('student_device_token_field'),
                    controller: _tokenCtrl,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      labelText: 'Device Pairing Token',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (widget.controller.statusMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    widget.controller.statusMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            if (paired == null)
              FilledButton(
                key: const Key('student_device_pair_submit_button'),
                onPressed: busy ? null : _pair,
                child: const Text('Pair Device'),
              ),
          ],
        );
      },
    );
  }
}
