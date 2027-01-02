import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/accessibility/accessibility_controller.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

enum _AuthMethodTab {
  emailPassword,
  emailOtp,
  phoneOtp,
}

/// Reusable, accessible authentication form shared by Teacher Login and
/// Institution Administration Login.
///
/// Organizes all four backend authentication methods cleanly:
/// 1. Continue with Google (backend OIDC ID token verification)
/// 2. Email & Password (with show/hide toggle and forgot-password OTP reset)
/// 3. Email OTP (send code -> verify code with resend countdown)
/// 4. Phone OTP (E.164 phone -> send code -> verify code with resend countdown)
/// Plus invitation-based account activation (never unrestricted public signup).
class PortalAuthForm extends StatefulWidget {
  const PortalAuthForm({
    super.key,
    required this.adminPortal,
    required this.onAuthenticated,
    this.loginScope,
    this.showInvitationFlow = true,
    this.showPhoneOtp = true,
    this.resendCooldownSeconds = 60,
    this.initialInvitationToken,
    this.initialResetEmail,
  });

  final bool adminPortal;
  final PortalLoginScope? loginScope;
  final void Function(PortalRole role) onAuthenticated;
  final bool showInvitationFlow;
  final bool showPhoneOtp;
  final int resendCooldownSeconds;
  final String? initialInvitationToken;
  final String? initialResetEmail;

  @override
  State<PortalAuthForm> createState() => _PortalAuthFormState();
}

class _PortalAuthFormState extends State<PortalAuthForm> {
  _AuthMethodTab _selectedMethod = _AuthMethodTab.emailPassword;

  // Email & Password controllers
  final _pwFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  // Email OTP state
  final _emailOtpFormKey = GlobalKey<FormState>();
  final _otpEmailController = TextEditingController();
  final _emailOtpCodeController = TextEditingController();
  bool _emailOtpSent = false;

  // Phone OTP state
  final _phoneOtpFormKey = GlobalKey<FormState>();
  final _otpPhoneController = TextEditingController();
  final _phoneOtpCodeController = TextEditingController();
  bool _phoneOtpSent = false;

  // Resend countdown timer
  Timer? _resendTimer;
  int _resendSecondsRemaining = 0;

  // Inline feedback
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    final token = widget.initialInvitationToken?.trim();
    final resetEmail = widget.initialResetEmail?.trim();
    if (widget.showInvitationFlow && token != null && token.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openInvitationActivationDialog(initialToken: token);
        }
      });
    } else if (resetEmail != null && resetEmail.isNotEmpty) {
      _emailController.text = resetEmail;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openPasswordResetDialog(initialEmail: resetEmail);
        }
      });
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _otpEmailController.dispose();
    _emailOtpCodeController.dispose();
    _otpPhoneController.dispose();
    _phoneOtpCodeController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() {
      _resendSecondsRemaining = widget.resendCooldownSeconds;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsRemaining <= 1) {
        timer.cancel();
        setState(() => _resendSecondsRemaining = 0);
      } else {
        setState(() => _resendSecondsRemaining -= 1);
      }
    });
  }

  void _switchMethod(_AuthMethodTab tab) {
    if (_selectedMethod == tab) return;
    setState(() {
      _selectedMethod = tab;
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter your email address.';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(v)) return 'Enter a valid email address.';
    return null;
  }

  String? _validatePhone(String? value) {
    final v = value?.trim().replaceAll(RegExp(r'[\s\-()]+'), '') ?? '';
    if (v.isEmpty) return 'Please enter your phone number.';
    final e164 = RegExp(r'^\+[1-9]\d{6,14}$');
    if (!e164.hasMatch(v)) {
      return 'Enter a valid phone number in international format (e.g. +919876543210).';
    }
    return null;
  }

  String? _validateOtpCode(String? value) {
    final v = value?.trim() ?? '';
    if (v.length < 4 || v.length > 12) {
      return 'Enter the verification code sent to you.';
    }
    return null;
  }

  Future<void> _handleGoogleSignIn() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    final result = await auth.loginWithGoogle(
      adminPortal: widget.adminPortal,
      scope: widget.loginScope,
    );
    if (!mounted) return;
    if (result.success && result.destinationRole != null) {
      widget.onAuthenticated(result.destinationRole!);
    } else if (result.message != null) {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _handlePasswordLogin() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    if (!(_pwFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });

    final result = await auth.loginWithPassword(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      adminPortal: widget.adminPortal,
      scope: widget.loginScope,
    );
    if (!mounted) return;
    if (result.success && result.destinationRole != null) {
      widget.onAuthenticated(result.destinationRole!);
    } else {
      setState(() {
        _errorMessage = result.message ?? 'Sign-in failed. Please try again.';
      });
    }
  }

  Future<void> _handleSendEmailOtp() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    final emailErr = _validateEmail(_otpEmailController.text);
    if (emailErr != null) {
      setState(() => _errorMessage = emailErr);
      return;
    }
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    final result = await auth.requestEmailOtp(
      email: _otpEmailController.text.trim(),
    );
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _emailOtpSent = true;
        _infoMessage = result.message;
      });
      _startResendCooldown();
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _handleVerifyEmailOtp() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    if (!(_emailOtpFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    final result = await auth.verifyEmailOtp(
      email: _otpEmailController.text.trim(),
      code: _emailOtpCodeController.text.trim(),
      adminPortal: widget.adminPortal,
      scope: widget.loginScope,
    );
    if (!mounted) return;
    if (result.success && result.destinationRole != null) {
      widget.onAuthenticated(result.destinationRole!);
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _handleSendPhoneOtp() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    final phoneErr = _validatePhone(_otpPhoneController.text);
    if (phoneErr != null) {
      setState(() => _errorMessage = phoneErr);
      return;
    }
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    final result = await auth.requestPhoneOtp(
      phone: _otpPhoneController.text.trim(),
    );
    if (!mounted) return;
    if (result.success) {
      setState(() {
        _phoneOtpSent = true;
        _infoMessage = result.message;
      });
      _startResendCooldown();
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _handleVerifyPhoneOtp() async {
    final auth = AuthScope.of(context);
    if (auth.isBusy) return;
    if (!(_phoneOtpFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });
    final result = await auth.verifyPhoneOtp(
      phone: _otpPhoneController.text.trim(),
      code: _phoneOtpCodeController.text.trim(),
      adminPortal: widget.adminPortal,
      scope: widget.loginScope,
    );
    if (!mounted) return;
    if (result.success && result.destinationRole != null) {
      widget.onAuthenticated(result.destinationRole!);
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _openPasswordResetDialog({String? initialEmail}) async {
    final auth = AuthScope.of(context);
    final successMsg = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordResetDialog(
        auth: auth,
        initialEmail: (initialEmail ?? _emailController.text).trim(),
        validateEmail: _validateEmail,
      ),
    );
    if (mounted && successMsg != null) {
      setState(() {
        _infoMessage = successMsg;
        _errorMessage = null;
      });
    }
  }

  Future<void> _openInvitationActivationDialog({String? initialToken}) async {
    final auth = AuthScope.of(context);
    final outcome = await showDialog<_InvitationActivationOutcome>(
      context: context,
      builder: (_) => _InvitationActivationDialog(
        auth: auth,
        initialToken: initialToken,
      ),
    );
    if (mounted && outcome != null) {
      if (outcome.email != null && outcome.email!.isNotEmpty) {
        _emailController.text = outcome.email!;
        _otpEmailController.text = outcome.email!;
      }
      setState(() {
        _selectedMethod = _AuthMethodTab.emailPassword;
        _infoMessage = outcome.message;
        _errorMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final accessibility = AccessibilityScope.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final busy = auth.isBusy;

    final effectiveError = _errorMessage ?? auth.sessionNotice;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (effectiveError != null) ...[
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('auth_error_banner'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: colorScheme.error),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      effectiveError,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_infoMessage != null) ...[
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('auth_info_banner'),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: colorScheme.secondary),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      _infoMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // 1. Continue with Google
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            key: const Key('auth_google_button'),
            onPressed: busy ? null : _handleGoogleSignIn,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Continue with Google'),
          ),
        ),

        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                'or sign in with',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Method switcher — avoids showing all fields simultaneously
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.center,
          children: [
            ChoiceChip(
              key: const Key('auth_tab_password'),
              label: const Text('Email & Password'),
              selected: _selectedMethod == _AuthMethodTab.emailPassword,
              onSelected: busy
                  ? null
                  : (_) {
                      accessibility.playClickSound();
                      _switchMethod(_AuthMethodTab.emailPassword);
                    },
            ),
            ChoiceChip(
              key: const Key('auth_tab_email_otp'),
              label: const Text('Email OTP'),
              selected: _selectedMethod == _AuthMethodTab.emailOtp,
              onSelected: busy
                  ? null
                  : (_) {
                      accessibility.playClickSound();
                      _switchMethod(_AuthMethodTab.emailOtp);
                    },
            ),
            if (widget.showPhoneOtp)
              ChoiceChip(
                key: const Key('auth_tab_phone_otp'),
                label: const Text('Phone OTP'),
                selected: _selectedMethod == _AuthMethodTab.phoneOtp,
                onSelected: busy
                    ? null
                    : (_) {
                        accessibility.playClickSound();
                        _switchMethod(_AuthMethodTab.phoneOtp);
                      },
              ),
          ],
        ),

        const SizedBox(height: AppSpacing.lg),

        if (_selectedMethod == _AuthMethodTab.emailPassword ||
            (_selectedMethod == _AuthMethodTab.phoneOtp &&
                !widget.showPhoneOtp))
          _buildEmailPasswordForm(busy),
        if (_selectedMethod == _AuthMethodTab.emailOtp)
          _buildEmailOtpForm(busy),
        if (widget.showPhoneOtp && _selectedMethod == _AuthMethodTab.phoneOtp)
          _buildPhoneOtpForm(busy),

        if (widget.showInvitationFlow) ...[
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              key: const Key('auth_activate_invitation_button'),
              onPressed: busy ? null : _openInvitationActivationDialog,
              icon: const Icon(Icons.mark_email_read_outlined, size: 18),
              label: const Text('Have an invitation? Activate your account'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildEmailPasswordForm(bool busy) {
    return Form(
      key: _pwFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('auth_email_field'),
            controller: _emailController,
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            textInputAction: TextInputAction.next,
            validator: _validateEmail,
            decoration: const InputDecoration(
              labelText: 'Email Address',
              hintText: 'name@institution.org',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            key: const Key('auth_password_field'),
            controller: _passwordController,
            enabled: !busy,
            obscureText: _obscurePassword,
            autofillHints: const <String>[AutofillHints.password],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handlePasswordLogin(),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter your password.';
              }
              return null;
            },
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                key: const Key('auth_toggle_password_visibility'),
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('auth_forgot_password_button'),
              onPressed: busy ? null : _openPasswordResetDialog,
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 52,
            child: FilledButton(
              key: const Key('auth_password_submit_button'),
              onPressed: busy ? null : _handlePasswordLogin,
              child: busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Sign In'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailOtpForm(bool busy) {
    return Form(
      key: _emailOtpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('auth_otp_email_field'),
            controller: _otpEmailController,
            enabled: !busy && !_emailOtpSent,
            keyboardType: TextInputType.emailAddress,
            validator: _validateEmail,
            decoration: const InputDecoration(
              labelText: 'Registered Email Address',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          if (_emailOtpSent) ...[
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              key: const Key('auth_email_otp_code_field'),
              controller: _emailOtpCodeController,
              enabled: !busy,
              keyboardType: TextInputType.number,
              validator: _validateOtpCode,
              onFieldSubmitted: (_) => _handleVerifyEmailOtp(),
              decoration: const InputDecoration(
                labelText: 'One-Time Verification Code',
                prefixIcon: Icon(Icons.pin_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            _emailOtpSent = false;
                            _emailOtpCodeController.clear();
                          });
                        },
                  child: const Text('Change email'),
                ),
                TextButton(
                  key: const Key('auth_email_otp_resend_button'),
                  onPressed: (busy || _resendSecondsRemaining > 0)
                      ? null
                      : _handleSendEmailOtp,
                  child: Text(
                    _resendSecondsRemaining > 0
                        ? 'Resend in ${_resendSecondsRemaining}s'
                        : 'Resend OTP',
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('auth_email_otp_verify_button'),
                onPressed: busy ? null : _handleVerifyEmailOtp,
                child: busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Verify & Sign In'),
              ),
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('auth_email_otp_send_button'),
                onPressed: busy ? null : _handleSendEmailOtp,
                child: busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Send OTP'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhoneOtpForm(bool busy) {
    return Form(
      key: _phoneOtpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('auth_otp_phone_field'),
            controller: _otpPhoneController,
            enabled: !busy && !_phoneOtpSent,
            keyboardType: TextInputType.phone,
            validator: _validatePhone,
            decoration: const InputDecoration(
              labelText: 'Registered Phone Number',
              hintText: '+919876543210',
              prefixIcon: Icon(Icons.phone_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          if (_phoneOtpSent) ...[
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              key: const Key('auth_phone_otp_code_field'),
              controller: _phoneOtpCodeController,
              enabled: !busy,
              keyboardType: TextInputType.number,
              validator: _validateOtpCode,
              onFieldSubmitted: (_) => _handleVerifyPhoneOtp(),
              decoration: const InputDecoration(
                labelText: 'SMS Verification Code',
                prefixIcon: Icon(Icons.sms_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            _phoneOtpSent = false;
                            _phoneOtpCodeController.clear();
                          });
                        },
                  child: const Text('Change number'),
                ),
                TextButton(
                  key: const Key('auth_phone_otp_resend_button'),
                  onPressed: (busy || _resendSecondsRemaining > 0)
                      ? null
                      : _handleSendPhoneOtp,
                  child: Text(
                    _resendSecondsRemaining > 0
                        ? 'Resend in ${_resendSecondsRemaining}s'
                        : 'Resend OTP',
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('auth_phone_otp_verify_button'),
                onPressed: busy ? null : _handleVerifyPhoneOtp,
                child: busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Verify & Sign In'),
              ),
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('auth_phone_otp_send_button'),
                onPressed: busy ? null : _handleSendPhoneOtp,
                child: busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Send OTP'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({
    required this.auth,
    required this.initialEmail,
    required this.validateEmail,
  });

  final AuthController auth;
  final String initialEmail;
  final String? Function(String?) validateEmail;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  bool _codeSent = false;
  bool _submitting = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset Password'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Enter your registered email address to receive a one-time password reset code.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('reset_email_field'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                enabled: !_codeSent && !_submitting,
                decoration: const InputDecoration(
                  labelText: 'Registered Email',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_codeSent) ...[
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('reset_code_field'),
                  controller: _codeCtrl,
                  keyboardType: TextInputType.number,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Verification Code',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('reset_new_password_field'),
                  controller: _newPasswordCtrl,
                  obscureText: true,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'New Password (min 10 chars, upper, lower, digit)',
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
              if (_info != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _info!,
                  style: TextStyle(color: Theme.of(context).colorScheme.primary),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('reset_submit_button'),
          onPressed: _submitting
              ? null
              : () async {
                  final emailErr = widget.validateEmail(_emailCtrl.text);
                  if (emailErr != null) {
                    setState(() => _error = emailErr);
                    return;
                  }
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  if (!_codeSent) {
                    final res = await widget.auth.requestPasswordReset(
                      email: _emailCtrl.text.trim(),
                    );
                    if (!mounted) return;
                    setState(() {
                      _submitting = false;
                      if (res.success) {
                        _codeSent = true;
                        _info = res.message;
                      } else {
                        _error = res.message;
                      }
                    });
                  } else {
                    final res = await widget.auth.confirmPasswordReset(
                      email: _emailCtrl.text.trim(),
                      code: _codeCtrl.text.trim(),
                      newPassword: _newPasswordCtrl.text,
                    );
                    if (!context.mounted) return;
                    if (res.success) {
                      Navigator.of(context).pop(res.message);
                    } else {
                      setState(() {
                        _submitting = false;
                        _error = res.message;
                      });
                    }
                  }
                },
          child: Text(_codeSent ? 'Update Password' : 'Send Reset Code'),
        ),
      ],
    );
  }
}

class _InvitationActivationDialog extends StatefulWidget {
  const _InvitationActivationDialog({
    required this.auth,
    this.initialToken,
  });

  final AuthController auth;
  final String? initialToken;

  @override
  State<_InvitationActivationDialog> createState() =>
      _InvitationActivationDialogState();
}

class _InvitationActivationDialogState
    extends State<_InvitationActivationDialog> {
  final _tokenCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  InvitationVerification? _verified;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final prefilled = widget.initialToken?.trim();
    if (prefilled != null && prefilled.isNotEmpty) {
      _tokenCtrl.text = prefilled;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _verifyToken();
        }
      });
    }
  }

  Future<void> _verifyToken() async {
    if (_tokenCtrl.text.trim().isEmpty || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final info = await widget.auth.verifyInvitation(
        token: _tokenCtrl.text.trim(),
      );
      if (!mounted) return;
      _nameCtrl.text = info.targetName;
      setState(() {
        _verified = info;
        _submitting = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Activate Invited Account'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Coiny accounts are created by invitation only. Enter the invitation token sent by your administrator.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('invitation_token_field'),
                controller: _tokenCtrl,
                enabled: _verified == null && !_submitting,
                decoration: const InputDecoration(
                  labelText: 'Invitation Token',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_verified != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.mintSwatch.cardFill,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.mintSwatch.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Institution: ${_verified!.institutionName}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        'Invited as: ${_verified!.invitedRole.replaceAll('_', ' ')}',
                      ),
                      Text('Name: ${_verified!.targetName}'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_verified!.hasRegisteredEmail) ...[
                  TextField(
                    key: const Key('invitation_email_field'),
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !_submitting,
                    decoration: const InputDecoration(
                      labelText: 'Registered Email Address',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_verified!.hasRegisteredPhone) ...[
                  TextField(
                    key: const Key('invitation_phone_field'),
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    enabled: !_submitting,
                    decoration: const InputDecoration(
                      labelText: 'Registered Phone Number (+countrycode...)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                TextField(
                  key: const Key('invitation_name_field'),
                  controller: _nameCtrl,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Display Name (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  key: const Key('invitation_password_field'),
                  controller: _passwordCtrl,
                  obscureText: true,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Set Password (optional, min 10 chars)',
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
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('invitation_submit_button'),
          onPressed: _submitting
              ? null
              : () async {
                  if (_tokenCtrl.text.trim().isEmpty) {
                    setState(
                      () => _error = 'Please enter your invitation token.',
                    );
                    return;
                  }
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    if (_verified == null) {
                      final info = await widget.auth.verifyInvitation(
                        token: _tokenCtrl.text.trim(),
                      );
                      if (!mounted) return;
                      _nameCtrl.text = info.targetName;
                      setState(() {
                        _verified = info;
                        _submitting = false;
                      });
                    } else {
                      final result = await widget.auth.acceptInvitation(
                        token: _tokenCtrl.text.trim(),
                        contactEmail: _emailCtrl.text.trim().isEmpty
                            ? null
                            : _emailCtrl.text.trim(),
                        contactPhone: _phoneCtrl.text.trim().isEmpty
                            ? null
                            : _phoneCtrl.text.trim(),
                        fullName: _nameCtrl.text.trim().isEmpty
                            ? null
                            : _nameCtrl.text.trim(),
                        password: _passwordCtrl.text.isEmpty
                            ? null
                            : _passwordCtrl.text,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).pop(
                        _InvitationActivationOutcome(
                          message:
                              '${result.message} You can now sign in using your verified method.',
                          email: _emailCtrl.text.trim().isEmpty
                              ? null
                              : _emailCtrl.text.trim(),
                        ),
                      );
                    }
                  } on ApiException catch (e) {
                    if (!mounted) return;
                    setState(() {
                      _submitting = false;
                      _error = e.message;
                    });
                  }
                },
          child: Text(
            _verified == null ? 'Verify Invitation' : 'Activate Account',
          ),
        ),
      ],
    );
  }
}

class _InvitationActivationOutcome {
  const _InvitationActivationOutcome({
    required this.message,
    this.email,
  });

  final String message;
  final String? email;
}
