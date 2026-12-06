import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/checkbox_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// KYC verification screen — BVN or NIN choice, ID input, consent, verify.
class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  String _selectedType = 'BVN';
  final _idController = TextEditingController();
  bool _consent = false;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _idController.dispose();
    super.dispose();
  }

  bool get _canVerify {
    final digits = _idController.text.replaceAll(RegExp(r'\D'), '');
    return digits.length == 11 && _consent && !_verifying;
  }

  void _handleVerify() async {
    setState(() => _verifying = true);
    setState(() => _error = null);
    try {
      final result = await ApiService().verifyKycIdentity(
        type: _selectedType,
        id: _idController.text,
        consent: _consent,
      );
      final user = result['user'];
      if (result['success'] != true ||
          user is! Map ||
          user['kycVerified'] != true) {
        throw const AppFailure.invalidResponse();
      }
      if (!mounted) return;
      appStore.setKycVerified(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Identity verified successfully.')),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
      }
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Verification failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  String get _label {
    return _selectedType == 'BVN'
        ? 'Bank Verification Number (BVN)'
        : 'National Identification Number (NIN)';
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
              Row(
                children: [
                  BackButton(
                    onPressed: () => Navigator.of(context)
                        .pushReplacementNamed(AppRoutes.home),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Verify your identity',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: kTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const Text(
                'Nigerian banking rules require a BVN or NIN to give you a funding account. '
                'Choose either one. Your ID is sent to our verification provider '
                'and stored encrypted for account verification.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: kTextMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedType = 'BVN'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          border: Border.all(
                            width: 1.5,
                            color: _selectedType == 'BVN'
                                ? Theme.of(context).primaryColor
                                : kBorderMedium,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          color: _selectedType == 'BVN'
                              ? Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.1)
                              : kBackground,
                        ),
                        child: Center(
                          child: Text(
                            'BVN',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _selectedType == 'BVN'
                                  ? Theme.of(context).primaryColor
                                  : kTextPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedType = 'NIN'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          border: Border.all(
                            width: 1.5,
                            color: _selectedType == 'NIN'
                                ? Theme.of(context).primaryColor
                                : kBorderMedium,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          color: _selectedType == 'NIN'
                              ? Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.1)
                              : kBackground,
                        ),
                        child: Center(
                          child: Text(
                            'NIN',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _selectedType == 'NIN'
                                  ? Theme.of(context).primaryColor
                                  : kTextPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AppInput(
                controller: _idController,
                label: _label,
                hint: '11 digits',
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                onChanged: (v) => setState(() {}),
              ),
              const SizedBox(height: 16),
              CheckboxRow(
                value: _consent,
                onChanged: (v) => setState(() => _consent = v),
                title:
                    'I consent to DataNaija securely sharing this number with its identity verification provider.',
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF9B1C12),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              AppButton(
                onPressed: _canVerify ? _handleVerify : null,
                child: Text(_verifying ? 'Checking...' : 'Verify'),
              ),
              const SizedBox(height: 12),
              const Text(
                'One ID can be linked to one DataNaija account.',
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
