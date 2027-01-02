import 'package:material_ui/material_ui.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/coiny_mascot.dart';

class DashboardNavItem {
  const DashboardNavItem({
    required this.keyName,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String keyName;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Responsive, keyboard- and screen-reader-friendly navigation shell shared by
/// Teacher and Institution Administrator dashboards.
///
/// Uses a side [NavigationRail] on wide Windows/tablet viewports and a [Drawer]
/// on compact mobile viewports so desktop layouts are never forced onto phones.
class DashboardShell extends StatelessWidget {
  const DashboardShell({
    super.key,
    required this.portalTitle,
    required this.userName,
    required this.institutionName,
    this.subtitle,
    required this.items,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onRefresh,
    required this.onOpenAccountSettings,
    required this.onLogout,
    required this.body,
    this.isLoading = false,
  });

  final String portalTitle;
  final String userName;
  final String institutionName;
  final String? subtitle;
  final List<DashboardNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onRefresh;
  final VoidCallback onOpenAccountSettings;
  final VoidCallback onLogout;
  final Widget body;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppConstants.expandedBreakpoint;
        final isExtraWide = constraints.maxWidth >= 1160;

        final headerActions = <Widget>[
          IconButton(
            key: const Key('dashboard_refresh_button'),
            tooltip: 'Refresh data',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: isLoading ? null : onRefresh,
          ),
          IconButton(
            key: const Key('dashboard_profile_button'),
            tooltip: 'Account Settings',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: onOpenAccountSettings,
          ),
          if (isWide)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: OutlinedButton.icon(
                key: const Key('dashboard_logout_button'),
                onPressed: onLogout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Logout'),
              ),
            )
          else
            IconButton(
              key: const Key('dashboard_logout_button'),
              tooltip: 'Logout',
              icon: const Icon(Icons.logout_rounded),
              onPressed: onLogout,
            ),
        ];

        final appBar = AppBar(
          automaticallyImplyLeading: !isWide,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$portalTitle  •  $institutionName',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              Text(
                subtitle != null ? '$userName  •  $subtitle' : userName,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: headerActions,
        );

        final mainContent = Column(
          children: [
            if (isLoading) const LinearProgressIndicator(minHeight: 3),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: body,
                  ),
                ),
              ),
            ),
          ],
        );

        if (isWide) {
          return Scaffold(
            appBar: appBar,
            body: SafeArea(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NavigationRail(
                    key: const Key('dashboard_navigation_rail'),
                    extended: isExtraWide,
                    selectedIndex: selectedIndex,
                    onDestinationSelected: onSelectIndex,
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: const CoinyMascot(
                        size: CoinyMascotSize.small,
                        showFrame: false,
                      ),
                    ),
                    destinations: [
                      for (final item in items)
                        NavigationRailDestination(
                          icon: Icon(item.icon, key: Key('nav_${item.keyName}')),
                          selectedIcon: Icon(item.selectedIcon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: mainContent),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          appBar: appBar,
          drawer: Drawer(
            key: const Key('dashboard_navigation_drawer'),
            child: SafeArea(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(
                        alpha: 0.45,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(portalTitle, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(userName, style: theme.textTheme.titleSmall),
                        Text(
                          institutionName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < items.length; i++)
                    ListTile(
                      key: Key('drawer_nav_${items[i].keyName}'),
                      selected: i == selectedIndex,
                      leading: Icon(
                        i == selectedIndex
                            ? items[i].selectedIcon
                            : items[i].icon,
                      ),
                      title: Text(items[i].label),
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectIndex(i);
                      },
                    ),
                ],
              ),
            ),
          ),
          body: SafeArea(child: mainContent),
        );
      },
    );
  }
}

/// Responsive grid for [DashboardMetricCard] items that wraps naturally
/// without fixed aspect ratios so cards never overflow at large text scales.
class DashboardMetricGrid extends StatelessWidget {
  const DashboardMetricGrid({
    super.key,
    required this.children,
  });

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final columns = maxWidth >= 900
            ? 4
            : maxWidth >= 520
            ? 2
            : 1;
        const spacing = AppSpacing.md;
        final itemWidth = (maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Summary KPI card used on Teacher and Institution Admin overview screens.
class DashboardMetricCard extends StatelessWidget {
  const DashboardMetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.swatch,
    this.caption,
  });

  final String label;
  final String value;
  final IconData icon;
  final AppPastelSwatch swatch;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isHighContrast = theme.colorScheme.brightness == Brightness.dark ||
        MediaQuery.highContrastOf(context);

    return Card(
      color: isHighContrast ? theme.colorScheme.surface : swatch.cardFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        side: BorderSide(
          color: isHighContrast ? theme.colorScheme.outline : swatch.border,
          width: isHighContrast ? 2 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: isHighContrast
                        ? theme.colorScheme.primaryContainer
                        : swatch.accentFill,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Icon(
                    icon,
                    color: isHighContrast
                        ? theme.colorScheme.onPrimaryContainer
                        : swatch.iconColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(value, style: theme.textTheme.headlineMedium),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(
                caption!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DashboardEmptyState extends StatelessWidget {
  const DashboardEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class PendingBackendBanner extends StatelessWidget {
  const PendingBackendBanner({
    super.key,
    required this.title,
    required this.details,
  });

  final String title;
  final String details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.pending_actions_rounded,
            color: theme.colorScheme.onSecondaryContainer,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  details,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared Account Settings view displaying verified identity methods, roles,
/// account linking/unlinking, password change, backend endpoint info, and logout.
class AccountSettingsSection extends StatefulWidget {
  const AccountSettingsSection({
    super.key,
    required this.onLoggedOut,
  });

  final VoidCallback onLoggedOut;

  @override
  State<AccountSettingsSection> createState() => _AccountSettingsSectionState();
}

class _AccountSettingsSectionState extends State<AccountSettingsSection> {
  String? _statusMessage;
  bool _isError = false;
  bool _busy = false;

  void _setFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isError = isError;
    });
  }

  Future<void> _handleLinkGoogle() async {
    final auth = AuthScope.of(context);
    setState(() => _busy = true);
    final res = await auth.linkGoogleAccount();
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.message != null) {
      _setFeedback(res.message!, isError: !res.success);
    }
  }

  Future<void> _handleUnlink(String identityId) async {
    final auth = AuthScope.of(context);
    setState(() => _busy = true);
    try {
      final msg = await auth.apiClient.unlinkIdentity(identityId: identityId);
      await auth.refreshProfile();
      _setFeedback(msg);
    } on ApiException catch (e) {
      _setFeedback(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openChangePasswordDialog() async {
    final auth = AuthScope.of(context);
    final msg = await showDialog<String>(
      context: context,
      builder: (_) => _ChangePasswordDialog(
        auth: auth,
        hasExistingPassword: auth.user?.hasPassword ?? false,
      ),
    );
    if (msg != null) {
      await auth.refreshProfile();
      _setFeedback(msg);
    }
  }

  Future<void> _openLinkContactDialog({required bool isPhone}) async {
    final auth = AuthScope.of(context);
    final msg = await showDialog<String>(
      context: context,
      builder: (_) => _LinkContactDialog(auth: auth, isPhone: isPhone),
    );
    if (msg != null) {
      await auth.refreshProfile();
      _setFeedback(msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.user;
    final perms = auth.permissions;
    final theme = Theme.of(context);

    if (user == null) {
      return const DashboardEmptyState(
        icon: Icons.person_off_outlined,
        title: 'Not Signed In',
        message: 'Sign in again to view your account details.',
      );
    }

    final verifiedCount = user.identities.where((i) => i.isVerified).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Account Settings', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        if (_statusMessage != null) ...[
          Card(
            color: _isError
                ? theme.colorScheme.errorContainer
                : theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  color: _isError
                      ? theme.colorScheme.onErrorContainer
                      : theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.fullName, style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text('Status: ${user.status}'),
                if (user.primaryEmail != null)
                  Text(
                    'Email: ${user.primaryEmail} (${user.emailVerified ? 'Verified' : 'Unverified'})',
                  ),
                if (user.primaryPhone != null)
                  Text(
                    'Phone: ${user.primaryPhone} (${user.phoneVerified ? 'Verified' : 'Unverified'})',
                  ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Linked Authentication Methods',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                if (user.identities.isEmpty)
                  const Text('No linked authentication methods recorded.')
                else
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final identity in user.identities)
                        InputChip(
                          key: Key('identity_chip_${identity.id}'),
                          avatar: const Icon(Icons.verified_user_outlined, size: 16),
                          label: Text(
                            '${identity.providerType}${identity.identifier != null ? ' (${identity.identifier})' : ''}',
                          ),
                          onDeleted: (!_busy && verifiedCount > 1)
                              ? () => _handleUnlink(identity.id)
                              : null,
                          deleteButtonTooltipMessage: 'Unlink authentication method',
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('account_link_google_button'),
                      onPressed: _busy ? null : _handleLinkGoogle,
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: const Text('Link Google'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('account_link_email_button'),
                      onPressed: _busy
                          ? null
                          : () => _openLinkContactDialog(isPhone: false),
                      icon: const Icon(Icons.email_outlined, size: 18),
                      label: const Text('Link / Verify Email'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('account_link_phone_button'),
                      onPressed: _busy
                          ? null
                          : () => _openLinkContactDialog(isPhone: true),
                      icon: const Icon(Icons.phone_outlined, size: 18),
                      label: const Text('Link / Verify Phone'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('account_change_password_button'),
                      onPressed: _busy ? null : _openChangePasswordDialog,
                      icon: const Icon(Icons.password_rounded, size: 18),
                      label: Text(
                        user.hasPassword ? 'Change Password' : 'Set Password',
                      ),
                    ),
                  ],
                ),
                if (perms != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Backend Permissions', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (perms.isTeacher)
                        Chip(
                          label: Text(
                            'Teacher (${perms.teacherScopes.length} institution)',
                          ),
                        ),
                      if (perms.isInstitutionAdmin)
                        Chip(
                          label: Text(
                            'Institution Admin (${perms.institutionAdminIds.length} institution)',
                          ),
                        ),
                      if (perms.isPlatformAdmin)
                        const Chip(label: Text('Platform Administrator')),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Backend Server: ${auth.apiClient.config.normalizedBaseUrl}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton.icon(
                      key: const Key('account_logout_button'),
                      onPressed: () async {
                        await auth.logout();
                        widget.onLoggedOut();
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Sign Out'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('account_logout_all_button'),
                      onPressed: () async {
                        await auth.logout(allSessions: true);
                        widget.onLoggedOut();
                      },
                      icon: const Icon(Icons.devices_other_rounded),
                      label: const Text('Sign Out All Devices'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({
    required this.auth,
    required this.hasExistingPassword,
  });

  final AuthController auth;
  final bool hasExistingPassword;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.hasExistingPassword ? 'Change Password' : 'Set Password'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.hasExistingPassword) ...[
              TextField(
                controller: _currentCtrl,
                obscureText: true,
                enabled: !_submitting,
                decoration: const InputDecoration(
                  labelText: 'Current Password',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            TextField(
              controller: _newCtrl,
              obscureText: true,
              enabled: !_submitting,
              decoration: const InputDecoration(
                labelText: 'New Password (min 10 chars, upper, lower, digit)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting
              ? null
              : () async {
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    final msg = await widget.auth.apiClient.changePassword(
                      currentPassword: widget.hasExistingPassword
                          ? _currentCtrl.text
                          : null,
                      newPassword: _newCtrl.text,
                    );
                    if (!context.mounted) return;
                    Navigator.of(context).pop(msg);
                  } on ApiException catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _submitting = false;
                      _error = e.message;
                    });
                  }
                },
          child: const Text('Save Password'),
        ),
      ],
    );
  }
}

class _LinkContactDialog extends StatefulWidget {
  const _LinkContactDialog({required this.auth, required this.isPhone});

  final AuthController auth;
  final bool isPhone;

  @override
  State<_LinkContactDialog> createState() => _LinkContactDialogState();
}

class _LinkContactDialogState extends State<_LinkContactDialog> {
  final _contactCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _codeSent = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _contactCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.isPhone
        ? 'Phone Number (+countrycode...)'
        : 'Email Address';
    return AlertDialog(
      title: Text(widget.isPhone ? 'Link Verified Phone' : 'Link Verified Email'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _contactCtrl,
              enabled: !_codeSent && !_submitting,
              keyboardType: widget.isPhone
                  ? TextInputType.phone
                  : TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_codeSent) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _codeCtrl,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Verification Code (OTP)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting
              ? null
              : () async {
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    if (!_codeSent) {
                      if (widget.isPhone) {
                        await widget.auth.apiClient.requestLinkPhone(
                          phone: _contactCtrl.text.trim(),
                        );
                      } else {
                        await widget.auth.apiClient.requestLinkEmail(
                          email: _contactCtrl.text.trim(),
                        );
                      }
                      if (!mounted) return;
                      setState(() {
                        _codeSent = true;
                        _submitting = false;
                      });
                    } else {
                      final msg = widget.isPhone
                          ? await widget.auth.apiClient.confirmLinkPhone(
                              phone: _contactCtrl.text.trim(),
                              code: _codeCtrl.text.trim(),
                            )
                          : await widget.auth.apiClient.confirmLinkEmail(
                              email: _contactCtrl.text.trim(),
                              code: _codeCtrl.text.trim(),
                            );
                      if (!context.mounted) return;
                      Navigator.of(context).pop(msg);
                    }
                  } on ApiException catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _submitting = false;
                      _error = e.message;
                    });
                  }
                },
          child: Text(_codeSent ? 'Verify & Link' : 'Send Code'),
        ),
      ],
    );
  }
}

/// Access denied fallback when an authenticated user lacks the required backend
/// role for a protected route.
class UnauthorizedPortalView extends StatelessWidget {
  const UnauthorizedPortalView({
    super.key,
    required this.title,
    required this.message,
    required this.onReturn,
  });

  final String title;
  final String message;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: DashboardEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Access Restricted',
              message: message,
              action: FilledButton(
                key: const Key('unauthorized_return_button'),
                onPressed: onReturn,
                child: const Text('Return to Welcome'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
