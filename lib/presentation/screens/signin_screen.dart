import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/phone_validator.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_error_banner.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_logo.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/checkbox_row.dart';
import 'package:flutter/material.dart';

/// Sign in screen — email/phone + password, remember me, fingerprint, sign up link.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.apiService});

  /// Injectable API service. Defaults to the app-wide [ApiService] instance;
  /// tests pass a stub so the sign in flow never touches the network.
  final ApiService? apiService;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with AppStateListener<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _confirmPassword = '';
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  String? _errorMessage;
  late final ApiService _apiService;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();
    _loadRememberedCredentials();
  }

  /// Fills the form from saved Remember Me credentials, if any.
  Future<void> _loadRememberedCredentials() async {
    await appStore.loadRememberedCredentials();
    if (!mounted) return;
    final phone = appStore.rememberedPhone;
    final password = appStore.rememberedPassword;
    if (phone != null && phone.isNotEmpty) {
      _emailController.text = phone;
    }
    if (password != null && password.isNotEmpty) {
      _passwordController.text = password;
    }
    setState(() {});
  }

  /// Signs in using saved credentials after a successful fingerprint check.
  Future<void> _handleFingerprintSignIn() async {
    final ok = await appStore.authenticateWithFingerprint();
    if (!ok || !mounted) return;

    // Save credentials for future fingerprint logins (Remember Me equivalent).
    await appStore.saveRememberedCredentials(
      phone: appStore.rememberedPhone ?? '',
      password: appStore.rememberedPassword ?? '',
    );

    // Perform sign in with the remembered credentials.
    final phone = appStore.rememberedPhone;
    final password = appStore.rememberedPassword;
    if (phone != null &&
        password != null &&
        phone.isNotEmpty &&
        password.isNotEmpty) {
      await _performSignIn(phone, password);
    }
  }

  Future<void> _handleSignIn() async {
    final identifier = _emailController.text.trim();
    final password = _passwordController.text;

    if (identifier.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your email or phone number')),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter a password with at least 6 characters')),
      );
      return;
    }

    await _performSignIn(identifier, password);
  }

  /// Shared sign-in logic: calls the API, saves Remember Me credentials, and
  /// navigates home on success.
  Future<void> _performSignIn(String identifier, String password) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final apiService = _apiService;
      final isEmail = identifier.contains('@');
      if (!isEmail && !isValidNigerianPhone(identifier)) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Enter a valid Nigerian phone number or email address.';
        });
        return;
      }
      final result = await apiService.signIn(identifier, password);
      final user = result['user'];
      final userMap =
          user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{};
      appStore.setPhone(userMap['phone']?.toString() ?? identifier);
      appStore.setKycVerified(userMap['kycVerified'] == true);
      appStore.setFingerprintEnabled(userMap['fingerprintEnabled'] == true);
      appStore.setBalanceHidden(userMap['balanceHidden'] == true);
      appRepository.syncBackendWalletAndTransaction(
        newBalance: (userMap['balance'] as num?)?.toInt(),
      );

      // Save credentials for Remember Me if the checkbox is checked.
      if (appStore.rememberMe) {
        await appStore.saveRememberedCredentials(
          phone: identifier,
          password: password,
        );
      } else {
        await appStore.clearRememberedCredentials();
      }

      appStore.setSignedIn(true);
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
      }
    } catch (e) {
      final failure = AppFailure.from(e);
      if (mounted) {
        setState(() => _errorMessage = failure.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Two-step password reset through the backend:
  /// 1. request a reset OTP by phone (`POST /api/auth/password/forgot`)
  /// 2. confirm with the OTP and a new password (`POST /api/auth/password/reset`).
  ///
  /// When the SMS provider is not configured (dev only), the backend returns
  /// a `devOtp` in the response. We surface it to the user so the flow stays
  /// testable without a live SMS gateway.
  Future<void> _showResetPasswordDialog() async {
    String phone = '';
    String otp = '';
    String newPassword = '';
    bool confirming = false;
    bool loading = false;
    String? error;
    String? devOtp;
    final phoneController = TextEditingController();
    final otpController = TextEditingController();
    final passwordController = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final devOtpCode = devOtp;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                confirming ? 'Enter reset code' : 'Reset password',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (error != null) ...[
                    Text(
                      error!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (devOtpCode != null && devOtpCode.isNotEmpty) ...[
                    Text(
                      'Dev OTP: $devOtpCode',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0A7A4C),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (!confirming) ...[
                    const Text(
                      'Enter your phone number to receive a reset code.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: kTextMuted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppInput(
                      controller: phoneController,
                      label: 'Phone Number',
                      hint: '08012345678',
                      keyboardType: TextInputType.phone,
                      onChanged: (value) => phone = value,
                    ),
                  ] else ...[
                    const Text(
                      'Enter the code sent to your phone and your new password.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: kTextMuted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppInput(
                      controller: otpController,
                      label: 'Reset Code',
                      hint: '6-digit code',
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      onChanged: (value) => otp = value,
                    ),
                    const SizedBox(height: 10),
                    AppInput(
                      controller: passwordController,
                      label: 'New Password',
                      hint: 'At least 6 characters',
                      obscureText: true,
                      onChanged: (value) => newPassword = value,
                    ),
                    const SizedBox(height: 8),
                    AppInput(
                      controller: _confirmPasswordController,
                      label: 'Confirm Password',
                      hint: 'At least 6 characters',
                      obscureText: true,
                      onChanged: (value) => _confirmPassword = value,
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed:
                      loading ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                AppButton(
                  enabled: !loading,
                  onPressed: () async {
                    if (!dialogContext.mounted) return;
                    setDialogState(() {
                      loading = true;
                      error = null;
                    });
                    try {
                      if (!confirming) {
                        final p = phone.trim();
                        if (!isValidNigerianPhone(p)) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            loading = false;
                            error = 'Enter a valid Nigerian phone number.';
                          });
                          return;
                        }
                        final data = await _apiService.requestPasswordReset(p);
                        if (!dialogContext.mounted) return;
                        devOtp = data['devOtp'] is String
                            ? data['devOtp'] as String
                            : null;
                        final otpCode = devOtp;
                        if (otpCode != null && otpCode.isNotEmpty) {
                          otp = otpCode;
                        }
                        setDialogState(() {
                          loading = false;
                          confirming = true;
                          phone = p;
                        });
                      } else {
                        if (otp.trim().isEmpty ||
                            otp.trim().length != 6 ||
                            newPassword.length < 6 ||
                            _confirmPassword.length < 6 ||
                            newPassword != _confirmPassword) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            loading = false;
                            error =
                                'Enter a 6-digit reset code and confirm new password (6+ characters) matching.';
                          });
                          return;
                        }
                        await _apiService.resetPassword(
                          phone: phone,
                          otp: otp.trim(),
                          newPassword: newPassword,
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Password reset. Sign in with your new password.',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (!dialogContext.mounted) return;
                      setDialogState(() {
                        loading = false;
                        error = AppFailure.from(e).message;
                      });
                    }
                  },
                  child: Text(
                    loading
                        ? 'Please wait...'
                        : (confirming ? 'Reset password' : 'Send reset code'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    phoneController.dispose();
    otpController.dispose();
    passwordController.dispose();
    _confirmPasswordController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kPagePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    // Official brand lockup: app mark + "Data Naija" wordmark.
                    const AppLogo(size: 96, variant: LogoVariant.lockup),
                    const SizedBox(height: 16),
                    const Text(
                      'Welcome Back',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Sign in to your account to continue',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: kTextMuted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              AppInput(
                controller: _emailController,
                label: 'Email or Phone Number',
                hint: 'Enter your email or phone number',
                keyboardType: TextInputType.emailAddress,
              ),
              AppInput(
                controller: _passwordController,
                label: 'Password',
                hint: 'Enter your password',
                obscureText: appStore.obscurePassword,
                suffixIcon: Icon(
                  appStore.obscurePassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                  size: 20,
                  color: kTextMuted,
                ),
                suffixOnTap: appStore.togglePasswordVisibility,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  // The checkbox row needs a bounded width, so it takes the
                  // space that is left over.
                  Expanded(
                    child: CheckboxRow(
                      value: appStore.rememberMe,
                      onChanged: (v) => appStore.setRememberMe(v),
                      title: 'Remember me',
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppLinkButton(
                    onPressed: _isLoading ? null : _showResetPasswordDialog,
                    child: const Text('Forgot Password?'),
                  ),
                ],
              ),
              if (appStore.fingerprintEnabled) ...[
                const SizedBox(height: 10),
                AppButton(
                  onPressed: _isLoading ? null : _handleFingerprintSignIn,
                  child: const Text('Sign in with fingerprint'),
                ),
              ],
              const SizedBox(height: 14),
              if (_errorMessage != null) ...[
                AppErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              AppButton(
                onPressed: _isLoading ? null : _handleSignIn,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Sign In'),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pushNamed(AppRoutes.signUp);
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: kTextPrimary,
                  side: const BorderSide(width: 1.5, color: kBorderMedium),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Create an Account'),
              ),
              const SizedBox(height: 22),
              const Text(
                'Secure and trusted',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: kTextMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
