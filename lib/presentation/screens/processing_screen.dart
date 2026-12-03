import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Processing screen — spinner while purchase is being processed.
class ProcessingScreen extends StatefulWidget {
  const ProcessingScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  String? _idempotencyKey;
  String? _transactionPin;
  String? _quoteId;
  bool _started = false;
  bool _submissionScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_submissionScheduled) return;
    _submissionScheduled = true;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is Map) {
      final idempotencyKey = arguments['idempotencyKey'];
      final transactionPin = arguments['transactionPin'];
      final quoteId = arguments['quoteId'];
      if (idempotencyKey is String) _idempotencyKey = idempotencyKey;
      if (transactionPin is String) _transactionPin = transactionPin;
      if (quoteId is String) _quoteId = quoteId;
    }
    _idempotencyKey ??= appStore.purchaseIdempotencyKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _submit();
    });
  }

  Future<void> _submit() async {
    if (_started) return;
    _started = true;
    try {
      final idempotencyKey = _idempotencyKey;
      final quoteId = _quoteId;
      if (idempotencyKey == null ||
          idempotencyKey.isEmpty ||
          quoteId == null ||
          quoteId.isEmpty) {
        throw const AppFailure.invalidResponse();
      }
      final data = await (widget.apiService ?? ApiService()).purchaseDataBundle(
        network: appStore.selectedNetwork,
        type: '${appStore.selectedGb} - ${appStore.selectedDays}',
        dataType: appStore.dataType,
        planId: appStore.selectedPlanId,
        phone: appStore.phone,
        quoteId: quoteId,
        idempotencyKey: idempotencyKey,
        transactionPin: _transactionPin,
      );
      if (!mounted) return;

      final transactionData = data['transaction'];
      if (transactionData is! Map) {
        throw const AppFailure.invalidResponse();
      }
      final tx = TransactionModel.fromBackend(
        Map<String, dynamic>.from(transactionData),
      );
      appRepository.syncBackendWalletAndTransaction(
        newBalance: (data['newBalance'] as num?)?.toInt(),
        transaction: tx,
      );

      if (data['pending'] == true || tx.status == 'Pending') {
        appStore.setPurchaseIdempotencyKey(null);
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.transactionDetail,
          arguments: tx,
        );
        return;
      }
      if (tx.status == 'Failed') {
        appStore.setPurchaseIdempotencyKey(null);
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.transactionDetail,
          arguments: tx,
        );
        return;
      }
      if (tx.status != 'Successful') {
        throw const AppFailure.invalidResponse();
      }
      appStore.setPurchaseIdempotencyKey(null);
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.success,
        arguments: tx,
      );
    } on PurchasePriceChangedFailure catch (failure) {
      if (!mounted) return;
      appStore.setPurchaseIdempotencyKey(null);
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.reviewPurchase,
        arguments: {'currentQuote': failure.quote},
      );
    } on AppFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
      Navigator.of(context).pushReplacementNamed(AppRoutes.reviewPurchase);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
        ),
      );
      Navigator.of(context).pushReplacementNamed(AppRoutes.reviewPurchase);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving mid-purchase would silently cancel the order.
      canPop: false,
      child: Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.rotate(
                      angle: _controller.value * 6.28,
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: CircularProgressIndicator(
                          strokeWidth: 6,
                          valueColor: AlwaysStoppedAnimation(
                            Theme.of(context).primaryColor,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                const Text(
                  'Processing...',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your data purchase is being processed. Please don\'t close the app.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: kTextMuted,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
