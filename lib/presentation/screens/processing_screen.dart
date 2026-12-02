import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'dart:math';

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
  late final String _idempotencyKey;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
    final random = Random.secure();
    _idempotencyKey =
        'purchase-${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(1 << 32)}';
    _submit();
  }

  Future<void> _submit() async {
    if (_started) return;
    _started = true;
    try {
      final data = await (widget.apiService ?? ApiService()).purchaseDataBundle(
        network: appStore.selectedNetwork,
        type: '${appStore.selectedGb} - ${appStore.selectedDays}',
        dataType: appStore.dataType,
        planId: appStore.selectedPlanId,
        phone: appStore.phone,
        idempotencyKey: _idempotencyKey,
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

      if (data['pending'] == true) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.transactionDetail,
          arguments: tx,
        );
        return;
      }
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.success,
        arguments: tx,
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
