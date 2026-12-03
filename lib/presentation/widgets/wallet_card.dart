import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:flutter/material.dart';

/// Wallet balance card (`.wal` in the prototype) with gradient background.
class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.balance,
    this.hideBalance = false,
    this.balanceLoading = false,
    this.balanceError,
    this.onToggleVisibility,
    this.onFund,
    this.onReferral,
    this.referralLabel = 'Referral',
    this.accountNumber,
    this.onCopyAccount,
  });

  final int balance;
  final bool hideBalance;
  final bool balanceLoading;
  final String? balanceError;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onFund;
  final VoidCallback? onReferral;
  final String referralLabel;
  final String? accountNumber;
  final VoidCallback? onCopyAccount;

  @override
  Widget build(BuildContext context) {
    final displayBalance = balanceLoading
        ? 'Loading…'
        : balanceError != null
            ? 'Unavailable'
            : hideBalance
                ? '₦ ••••••'
                : formatNaira(balance);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kWalletGradientStart, kWalletGradientEnd],
        ),
        borderRadius: BorderRadius.circular(kBorderRadiusWallet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Wallet Balance',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: kMutedOnWallet,
                        fontWeight: FontWeight.w500,
                        fontSize: kFontSizeLabel,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onToggleVisibility,
                child: Icon(
                  hideBalance ? Icons.visibility_off : Icons.visibility,
                  color: kMutedOnWallet,
                  size: kBigIconSize,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            displayBalance,
            style: const TextStyle(
              fontSize: 32,
              fontWeight: kWeightExtraBold,
              color: kTextOnAccent,
              letterSpacing: -0.02,
            ),
          ),
          if (balanceError != null) ...[
            const SizedBox(height: 4),
            Text(
              balanceError!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: kMutedOnWallet,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  variant: ButtonVariant.primaryWhite,
                  onPressed: onFund,
                  child: const Text(
                    'Fund Wallet',
                    style: TextStyle(
                      fontSize: kFontSizeButton,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (onReferral != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    variant: ButtonVariant.primaryWhite,
                    onPressed: onReferral,
                    child: Text(
                      referralLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: kFontSizeButton,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (accountNumber != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '$kMockBankName · $accountNumber',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: kTextOnAccent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppLinkButton(
                    onPressed: onCopyAccount,
                    child: const Text(
                      'Copy',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: kTextOnAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
