import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/biometric_auth.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_error_banner.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Security screen — fingerprint / Face ID sign-in and balance visibility.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen>
    with AppStateListener<SecurityScreen> {
  bool _biometricsAvailable = false;
  String? _errorMessage;

  ApiService get _api => widget.apiService ?? ApiService();

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    try {
      final available = await BiometricAuth.instance.isDeviceSupported;
      if (!mounted) return;
      setState(() => _biometricsAvailable = available);
    } catch (_) {}
  }

  /// Updates a security preference locally AND persists it to the server so
  /// it survives app reinstalls and device changes.
  Future<void> _persistPreference({
    bool? fingerprintEnabled,
    bool? balanceHidden,
  }) async {
    try {
      await _api.updateProfile(
        fingerprintEnabled: fingerprintEnabled,
        balanceHidden: balanceHidden,
      );
    } on AppFailure {
      // Non-fatal: local state is already updated. The server will sync on
      // the next bootstrap call.
    } catch (_) {}
  }

  Future<void> _toggleFingerprint(bool value) async {
    if (!_biometricsAvailable && value) {
      setState(() {
        _errorMessage = 'No fingerprint or face sensor found on this device.';
      });
      appStore.setFingerprintEnabled(false);
      return;
    }
    appStore.setFingerprintEnabled(value);
    await _persistPreference(fingerprintEnabled: value);
  }

  Future<void> _toggleBalanceVisible(bool visible) async {
    appStore.setBalanceHidden(!visible);
    await _persistPreference(balanceHidden: !visible);
  }

  @override
  Widget build(BuildContext context) {
    final fpEnabled = appStore.fingerprintEnabled;
    final canToggleFp = _biometricsAvailable || fpEnabled;
    final fpSubtitle = fpEnabled
        ? 'Sign in with ${BiometricAuth.instance.biometricName} instead of typing your password.'
        : 'Enable fingerprint sign-in.';

    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 10),
              Row(
                children: [
                  BackButton(
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.profile);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Security',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_errorMessage != null) ...[
                AppErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      leading: _avatar('FP'),
                      title: const Text('Fingerprint',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: kTextPrimary)),
                      subtitle: Text(fpSubtitle,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: kTextMuted)),
                      trailing: Switch(
                        value: fpEnabled,
                        onChanged: canToggleFp ? _toggleFingerprint : null,
                        activeThumbColor: kAccent,
                      ),
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      leading: _avatar('N'),
                      title: const Text('Show wallet balance',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: kTextPrimary)),
                      subtitle: const Text('Show or hide your balance on Home',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: kTextMuted)),
                      trailing: Switch(
                        value: !appStore.balanceHidden,
                        onChanged: _toggleBalanceVisible,
                        activeThumbColor: kAccent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(String label) => Container(
        width: 42,
        height: 42,
        decoration: const BoxDecoration(
          color: Color(0xFFE6F4EC),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(label,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: kAccent)),
        ),
      );
}
