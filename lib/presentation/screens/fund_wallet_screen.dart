import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/url_launcher_helper.dart';

/// Fund Wallet screen — card/USSD (hosted Paystack) or manual bank transfer.
class FundWalletScreen extends StatefulWidget {
  const FundWalletScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<FundWalletScreen> createState() => _FundWalletScreenState();
}

enum _FundingState { idle, awaitingPaystack, verifying, manualPending, credited }

class _FundWalletScreenState extends State<FundWalletScreen>
    with AppStateListener<FundWalletScreen> {
  final _amountController = TextEditingController(text: '1000');

  ApiService get _api => widget.apiService ?? ApiService();

  @override
  void initState() {
    super.initState();
    _amountController.text = appStore.fundAmount;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_amountController.text) ?? 0;
  bool get _canFund => _amount >= 100;

  bool _funding = false;
  String? _paymentReference;
  _FundingState _fundingState = _FundingState.idle;
  String? _manualReference;
  String? _bankName;
  String? _accountName;
  String? _accountNumber;

  Future<void> _startFunding() async {
    if (_funding) return;
    setState(() { _funding = true; _fundingState = _FundingState.idle; });
    try {
      appStore.setFundAmount(_amountController.text);
      final result = await _api.fundWallet(
        amount: _amount,
        method: appStore.paymentMethod,
      );
      if (!mounted) return;

      if (result['requiresApproval'] == true) {
        setState(() {
          _manualReference = result['reference'] as String?;
          _bankName = result['bankName'] as String?;
          _accountName = result['accountName'] as String?;
          _accountNumber = result['accountNumber'] as String?;
          _fundingState = _FundingState.manualPending;
        });
        return;
      }

      final authorizationUrl = result['authorizationUrl'];
      final reference = result['reference'];
      if (authorizationUrl is! String ||
          authorizationUrl.isEmpty ||
          reference is! String ||
          reference.isEmpty) {
        throw const AppFailure.invalidResponse();
      }
      setState(() {
        _paymentReference = reference;
        _fundingState = _FundingState.awaitingPaystack;
      });
      final launched = await UrlLauncher.launch(authorizationUrl);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not open the payment page. Please try again.')),
        );
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() => _fundingState = _FundingState.idle);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _fundingState = _FundingState.idle);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start wallet funding. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _funding = false);
    }
  }

  Future<void> _verifyFunding() async {
    final reference = _paymentReference;
    if (reference == null || _funding) return;
    setState(() { _funding = true; _fundingState = _FundingState.verifying; });
    try {
      final result = await _api.verifyWalletFunding(reference: reference);
      if (!mounted) return;

      if (result['success'] == true) {
        final balance = (result['newBalance'] as num?)?.toInt();
        if (balance != null) {
          appRepository.syncBackendWalletAndTransaction(newBalance: balance);
        }
        setState(() {
          _paymentReference = null;
          _fundingState = _FundingState.credited;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['credited'] == true
                ? 'Payment confirmed. Wallet credited.'
                : 'Payment is already confirmed.'),
          ),
        );
      } else {
        setState(() => _fundingState = _FundingState.awaitingPaystack);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment not yet confirmed. Complete the payment and try again.'),
            duration: Duration(seconds: 4),
          ),
        );
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() => _fundingState = _FundingState.awaitingPaystack);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _funding = false);
    }
  }

  Widget _backHeader() => Row(
        children: [
          BackButton(
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                Navigator.of(context).pushReplacementNamed(AppRoutes.wallet);
              }
            },
          ),
          const SizedBox(width: 8),
          const Text(
            'Fund Wallet',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: kTextPrimary),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    // ── Manual bank-transfer pending ─────────────────────────────────────
    if (_fundingState == _FundingState.manualPending) {
      return Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kPagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                _backHeader(),
                const SizedBox(height: 20),
                _ManualPendingCard(
                  reference: _manualReference,
                  bankName: _bankName,
                  accountName: _accountName,
                  accountNumber: _accountNumber,
                  amount: _amount,
                  onDismiss: () => setState(() {
                    _fundingState = _FundingState.idle;
                    _manualReference = null;
                  }),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // ── Wallet credited ───────────────────────────────────────────────────
    if (_fundingState == _FundingState.credited) {
      return Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(kPagePadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.check_circle,
                    color: Color(0xFF0A7A4C), size: 64),
                const SizedBox(height: 16),
                const Text('Wallet credited!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: kTextPrimary)),
                const SizedBox(height: 8),
                const Text(
                    'Your payment was confirmed and your wallet has been topped up.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kTextMuted, fontSize: 14)),
                const SizedBox(height: 24),
                AppButton(
                  onPressed: () => Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.wallet),
                  child: const Text('Go to wallet'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // ── Main funding form ─────────────────────────────────────────────────
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kPagePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              _backHeader(),
              const SizedBox(height: 20),
              AppInput(
                controller: _amountController,
                label: 'Enter Amount (₦)',
                hint: '',
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [1000, 2000, 5000, 10000].map((amount) {
                    final isSelected = _amount == amount;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () {
                          _amountController.text = amount.toString();
                          appStore.setFundAmount(amount.toString());
                          setState(() {});
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            border: Border.all(
                              width: 1.5,
                              color: isSelected
                                  ? Theme.of(context).primaryColor
                                  : kBorderMedium,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            color: isSelected
                                ? Theme.of(context)
                                    .primaryColor
                                    .withValues(alpha: 0.1)
                                : kBackground,
                          ),
                          child: Center(
                            child: Text(
                              formatNaira(amount),
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? Theme.of(context).primaryColor
                                      : kTextPrimary),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Select Payment Method',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary)),
              const SizedBox(height: 10),
              ...['Card Payment', 'USSD'].map((method) {
                final isSelected = appStore.paymentMethod == method;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: ElevatedButton(
                      onPressed: () {
                        appStore.setPaymentMethod(method);
                        setState(() {});
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelected
                            ? Theme.of(context)
                                .primaryColor
                                .withValues(alpha: 0.1)
                            : kSurface,
                        foregroundColor: isSelected
                            ? Theme.of(context).primaryColor
                            : kTextPrimary,
                        elevation: 0,
                        side: BorderSide(
                          width: 1.5,
                          color: isSelected
                              ? Theme.of(context).primaryColor
                              : kBorderMedium,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        alignment: Alignment.centerLeft,
                        minimumSize: const Size(0, 56),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(method,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600)),
                          ),
                          if (isSelected)
                            const Text('Selected',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: kTextMuted)),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              // ── Paystack awaiting-confirmation state ──────────────────
              if (_fundingState == _FundingState.awaitingPaystack ||
                  _fundingState == _FundingState.verifying) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFECB3)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Awaiting payment confirmation',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF6D4C00))),
                      SizedBox(height: 4),
                      Text(
                          'Complete the payment in the browser tab that opened, '
                          'then tap the button below to confirm.',
                          style: TextStyle(
                              fontSize: 13, color: Color(0xFF6D4C00))),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                AppLinkButton(
                  fullWidth: true,
                  onPressed:
                      (_funding || _fundingState == _FundingState.verifying)
                          ? null
                          : _verifyFunding,
                  child: Text(_fundingState == _FundingState.verifying
                      ? 'Checking payment…'
                      : 'I have completed payment'),
                ),
              ],

              const SizedBox(height: 14),
              AppButton(
                onPressed: _canFund &&
                        !_funding &&
                        _fundingState != _FundingState.awaitingPaystack &&
                        _fundingState != _FundingState.verifying
                    ? _startFunding
                    : null,
                child: Text(_funding ? 'Opening payment…' : 'Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card shown when the backend approves a manual / bank-transfer request.
class _ManualPendingCard extends StatelessWidget {
  const _ManualPendingCard({
    required this.reference,
    required this.bankName,
    required this.accountName,
    required this.accountNumber,
    required this.amount,
    required this.onDismiss,
  });

  final String? reference;
  final String? bankName;
  final String? accountName;
  final String? accountNumber;
  final int amount;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4EC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFB2DFC5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Transfer to this account',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: kTextPrimary)),
          const SizedBox(height: 12),
          if (bankName != null) _row('Bank', bankName!),
          if (accountName != null) _row('Account name', accountName!),
          if (accountNumber != null) _copyRow(context, accountNumber!),
          _row('Amount', formatNaira(amount)),
          if (reference != null) _row('Reference', reference!),
          const SizedBox(height: 8),
          const Text(
              'Your wallet will be credited once our team confirms the transfer. '
              'This usually takes a few minutes during business hours.',
              style: TextStyle(fontSize: 12, color: kTextMuted)),
          const SizedBox(height: 12),
          AppButton(onPressed: onDismiss, child: const Text('Done')),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text('$label: ',
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: kTextMuted)),
            Expanded(
                child: Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: kTextPrimary))),
          ],
        ),
      );

  Widget _copyRow(BuildContext context, String acctNumber) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            const Text('Account number: ',
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: kTextMuted)),
            Expanded(
                child: Text(acctNumber,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        color: kTextPrimary))),
            GestureDetector(
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: acctNumber));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Account number copied')));
                }
              },
              child: const Icon(Icons.copy, size: 18, color: kAccent),
            ),
          ],
        ),
      );
}
