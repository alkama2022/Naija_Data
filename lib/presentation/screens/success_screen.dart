import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:flutter/material.dart';

/// Purchase Successful screen — confirmation with receipt details.
class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final argument = ModalRoute.of(context)?.settings.arguments;
    final transaction =
        argument is TransactionModel && argument.status == 'Successful'
            ? argument
            : null;

    if (transaction == null) {
      return Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(kPagePadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Purchase status unavailable',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'We cannot confirm a successful purchase. Check your '
                    'transaction history before trying again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kTextMuted, height: 1.45),
                  ),
                  const SizedBox(height: 18),
                  AppButton(
                    child: const Text('View Transactions'),
                    onPressed: () => Navigator.of(context)
                        .pushReplacementNamed(AppRoutes.transactions),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isData = transaction.typeKey == 'd';
    final priceText = formatNaira(transaction.amount.abs());

    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kPagePadding),
            child: Column(
              children: [
                const SizedBox(height: 60),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A7A4C),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Purchase Successful',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isData
                      ? 'Your data purchase was confirmed.'
                      : 'Your transaction was confirmed.',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: kTextMuted,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _kvRow(
                        isData ? 'Phone Number' : 'Recipient',
                        transaction.phone,
                      ),
                      _kvRow(isData ? 'Data Bundle' : 'Service',
                          transaction.subtitle),
                      _kvRow('Amount', priceText),
                      _kvRow('Reference ID', transaction.ref),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                AppButton(
                  child: const Text('View Transaction'),
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed(
                      AppRoutes.transactionDetail,
                      arguments: transaction,
                    );
                  },
                ),
                const SizedBox(height: 8),
                AppLinkButton(
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      AppRoutes.home,
                      (route) => route.isFirst,
                    );
                  },
                  child: const Text('Back to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: kTextMuted,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: kTextPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
