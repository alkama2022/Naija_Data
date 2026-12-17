import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/biometric_auth.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_error_banner.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Security screen — fingerprint / Face ID sign-in and balance visibility.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen>
    with AppStateListener<SecurityScreen> {
  bool _biometricsAvailable = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  /// Checks whether the device has a biometric sensor. Runs in the background
  /// so it never blocks the UI.
  Future<void> _checkBiometrics() async {
    try {
      final available = await BiometricAuth.instance.isDeviceSupported;
      if (!mounted) return;
      setState(() {
        _biometricsAvailable = available;
      });
    } catch (_) {
      if (!mounted) return;
    }
  }

  Future<void> _toggleFingerprint(bool value) async {
    if (!_biometricsAvailable && value) {
      setState(() {
        _errorMessage =
            'No fingerprint or face sensor found on this device.';
        appStore.setFingerprintEnabled(false);
      });
      return;
    }
    appStore.setFingerprintEnabled(value);
  }

  @override
  Widget build(BuildContext context) {
    final fpEnabled = appStore.fingerprintEnabled;
    final canToggleFp = _biometricsAvailable || fpEnabled;
    final fpSubtitle = fpEnabled
        ? 'Sign in with ${BiometricAuth.instance.biometricName} '
            'instead of typing your password.'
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
                padding: const EdgeInsets.all(0),
                child: Column(
                  children: [
                    ...[
                      {
                        'ab': 'FP',
                        'name': 'Fingerprint',
                        'sub': fpSubtitle,
                      },
                      {
                        'ab': 'N',
                        'name': 'Show wallet balance',
                        'sub': 'Show or hide your balance on Home',
                      },
                    ].map((r) {
                      final ab = r['ab'] as String;
                      final isFp = ab == 'FP';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4EC),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              ab,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: kAccent,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          r['name'] as String,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: kTextPrimary,
                          ),
                        ),
                        subtitle: Text(
                          r['sub'] as String,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: kTextMuted,
                          ),
                        ),
                        trailing: Switch(
                          value: isFp ? fpEnabled : !appStore.balanceHidden,
                          onChanged: isFp
                              ? (canToggleFp
                                  ? (value) => _toggleFingerprint(value)
                                  : null)
                              : (value) =>
                                  appStore.setBalanceHidden(!value),
                          activeThumbColor: kAccent,
                        ),
                      );
                    }),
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
}
