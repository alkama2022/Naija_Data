import 'dart:math';

import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/data/models/purchase_quote.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Review Purchase screen — summary of data purchase before confirmation.
class ReviewPurchaseScreen extends StatefulWidget {
  const ReviewPurchaseScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<ReviewPurchaseScreen> createState() => _ReviewPurchaseScreenState();
}

class _ReviewPurchaseScreenState extends State<ReviewPurchaseScreen>
    with AppStateListener<ReviewPurchaseScreen> {
  bool _submitting = false;
  bool _loadingQuote = false;
  bool _routeArgumentsRead = false;
  bool _priceChanged = false;
  String? _quoteError;
  PurchaseQuote? _quote;

  ApiService get _api => widget.apiService ?? ApiService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeArgumentsRead) return;
    _routeArgumentsRead = true;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is Map && arguments['currentQuote'] is PurchaseQuoteChange) {
      final changed = arguments['currentQuote'] as PurchaseQuoteChange;
      final planId = appStore.selectedPlanId;
      if (planId != null) {
        _quote = PurchaseQuote(
          quoteId: changed.quoteId,
          planId: planId,
          sellingPrice: changed.sellingPrice,
          expiresAt: changed.expiresAt,
        );
        _priceChanged = true;
        _loadingQuote = false;
        return;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadQuote();
    });
  }

  Future<void> _loadQuote() async {
    if (_loadingQuote) return;
    setState(() {
      _loadingQuote = true;
      _quoteError = null;
    });
    try {
      final planId = appStore.selectedPlanId;
      if (planId == null || planId.isEmpty) {
        throw const AppFailure.invalidResponse();
      }
      final quote = await _api.requestPurchaseQuote(planId: planId);
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _loadingQuote = false;
        _priceChanged = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _quote = null;
        _quoteError = failure.message;
        _loadingQuote = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _quote = null;
        _quoteError = 'Could not get the current bundle price.';
        _loadingQuote = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosenText =
        '${appStore.dataType} · ${appStore.selectedGb} - ${appStore.selectedDays}';
    final quote = _quote;
    final expired = quote != null && !quote.expiresAt.isAfter(DateTime.now());
    final priceText =
        quote == null ? 'Unavailable' : formatNaira(quote.sellingPrice);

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
                    onPressed: _cancelReview,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Review Purchase',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: kAccent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.sim_card_outlined,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        appStore.selectedNetwork,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kTextPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _kvRow('Phone Number', appStore.phone),
                    _kvRow('Data Bundle', chosenText),
                    _kvRow('Price', priceText),
                    const Divider(height: 1),
                    _kvRow('Total', priceText, isTotal: true),
                    if (quote != null)
                      _kvRow(
                        'Quote expires',
                        quote.expiresAt.toLocal().toString().substring(0, 16),
                      ),
                  ],
                ),
              ),
              if (_priceChanged)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    'The supplier price changed. Review the new total and confirm again to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF8A5A00),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (_quoteError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Column(
                    children: [
                      Text(
                        _quoteError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kTextMuted),
                      ),
                      TextButton(
                        onPressed: _loadingQuote ? null : _loadQuote,
                        child: const Text('Refresh price'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.all(kPagePadding),
                child: Column(
                  children: [
                    AppButton(
                      onPressed: _loadingQuote || _submitting || quote == null
                          ? null
                          : expired
                              ? _loadQuote
                              : _confirmPurchase,
                      child: Text(
                        _loadingQuote
                            ? 'Getting price...'
                            : expired
                                ? 'Refresh expired quote'
                                : 'Confirm Purchase',
                      ),
                    ),
                    const SizedBox(height: 8),
                    AppLinkButton(
                      fullWidth: true,
                      onPressed: _cancelReview,
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kvRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
              color: isTotal ? kTextPrimary : kTextMuted,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isTotal ? const Color(0xFF0B7A4B) : kTextPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmPurchase() async {
    final quote = _quote;
    if (_submitting || quote == null) return;
    if (!quote.expiresAt.isAfter(DateTime.now())) {
      await _loadQuote();
      return;
    }
    setState(() => _submitting = true);
    try {
      final profile = await ApiService().getCurrentUser();
      final user = profile['user'];
      if (user is! Map || user['pinSet'] is! bool) {
        throw const AppFailure.invalidResponse();
      }

      String? transactionPin;
      if (user['pinSet'] == true) {
        transactionPin = await _askForTransactionPin();
        if (transactionPin == null || !mounted) return;
      }

      var idempotencyKey = appStore.purchaseIdempotencyKey;
      if (idempotencyKey == null) {
        final random = Random.secure();
        idempotencyKey =
            'purchase-${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(1 << 32)}';
        appStore.setPurchaseIdempotencyKey(idempotencyKey);
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.processing,
        arguments: {
          'idempotencyKey': idempotencyKey,
          'quoteId': quote.quoteId,
          if (transactionPin != null) 'transactionPin': transactionPin,
        },
      );
    } on AppFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not verify purchase requirements. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _cancelReview() {
    appStore.setPurchaseIdempotencyKey(null);
    Navigator.of(context).pushReplacementNamed(AppRoutes.selectBundle);
  }

  Future<String?> _askForTransactionPin() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enter transaction PIN'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Transaction PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}
