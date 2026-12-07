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
  bool _checkingBiometrics = true;
  bool _biometricsAvailable = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final available = await BiometricAuth.instance.isDeviceSupported;
    if (!mounted) return;
    setState(() {
      _biometricsAvailable = available;
      _checkingBiometrics = false;
    });
  }

  Future<void> _toggleFingerprint(bool value) async {
    setState(() => _errorMessage = null);

    if (value && !_biometricsAvailable) {
      setState(() {
        _errorMessage =
            'No fingerprint or face sensor found on this device.';
        appStore.setFingerprintEnabled(false);
      });
      return;
    }

    await appStore.setFingerprintEnabled(value);
  }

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
                        'name': 'Fingerprint sign-in',
                        'sub': fpSubtitle,
                        'available': _biometricsAvailable,
                      },
                      {
                        'ab': 'N',
                        'name': 'Show wallet balance',
                        'sub': 'Show or hide your balance on Home',
                      },
                    ].map((r) {
                      final isFp = r['ab'] == 'FP';
                      final isActive = !isFp && !appStore.balanceHidden;
                      final fpAvailable = isFp ? r['available'] as bool : true;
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
                              r['ab']!,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: kAccent,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          r['name']!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: kTextPrimary,
                          ),
                        ),
                        subtitle: Text(
                          r['sub']!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: kTextMuted,
                          ),
                        ),
                        trailing: Switch(
                          value: isFp ? fpEnabled : !appStore.balanceHidden,
                          onChanged: isFp
                              ? (!_checkingBiometrics && fpAvailable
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
              if (_checkingBiometrics)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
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
