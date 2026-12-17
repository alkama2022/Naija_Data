import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Transaction Details screen — full details of a single transaction.
/// Converted to StatefulWidget to support pending-order status re-check.
class TransactionDetailScreen extends StatefulWidget {
  const TransactionDetailScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  TransactionModel? _tx;
  bool _reconciling = false;

  ApiService get _api => widget.apiService ?? ApiService();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tx ??= ModalRoute.of(context)!.settings.arguments as TransactionModel?;
  }

  /// Re-checks a pending order with the backend and updates the displayed
  /// transaction. Reserved funds are released automatically on confirmed
  /// failure, or the status flips to Successful on confirmed delivery.
  Future<void> _reconcile() async {
    final tx = _tx;
    if (tx == null || _reconciling) return;
    final ref = tx.ref;
    if (ref.isEmpty) return;

    setState(() => _reconciling = true);
    try {
      final result = await _api.reconcileOrder(reference: ref);
      if (!mounted) return;
      final txData = result['transaction'];
      if (txData is Map) {
        final updated = TransactionModel.fromBackend(
            Map<String, dynamic>.from(txData));
        final balance = (result['newBalance'] as num?)?.toInt();
        setState(() => _tx = updated);
        appRepository.syncBackendWalletAndTransaction(
          newBalance: balance,
          transaction: updated,
        );
        final message = updated.status == 'Successful'
            ? 'Order confirmed! Data delivered successfully.'
            : updated.status == 'Failed'
                ? 'Provider rejected the order. Your reserved funds have been returned.'
                : 'Your order is still being verified. Check again shortly.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Could not re-check order status. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _reconciling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = _tx;

    if (tx == null) {
      return const Scaffold(
        body: Center(child: Text('Transaction not found')),
      );
    }

    final isPending = tx.status == 'Pending' || tx.status == 'Processing';

    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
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
                          .pushReplacementNamed(AppRoutes.transactions);
                    }
                  },
                ),
                const SizedBox(width: 8),
                const Text(
                  'Transaction Details',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: tx.iconColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              tx.letter,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    tx.status,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: tx.statusColor,
                                    ),
                                  ),
                                  if (isPending) ...[
                                    const SizedBox(width: 6),
                                    const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${tx.title} · ${tx.subtitle}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: kTextMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isPending) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8E1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFFECB3)),
                        ),
                        child: const Text(
                          'Your data delivery is being verified. '
                          'Your funds remain reserved until the order is confirmed or cancelled.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF6D4C00)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _kvRow(
                        'Amount',
                        '${tx.amount > 0 ? '+' : '-'}${formatNaira(tx.amount)}',
                        valueColor: tx.amount > 0
                            ? kAmountPositive
                            : kAmountNegative),
                    _kvRow('Phone Number', tx.phone),
                    _kvRow('Date & Time', tx.date),
                    _kvRow('Reference ID', tx.ref),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.all(kPagePadding),
              child: Column(
                children: [
                  // ── Pending-order re-check ──────────────────────────────
                  if (isPending) ...[
                    AppButton(
                      onPressed: _reconciling ? null : _reconcile,
                      child: Text(_reconciling
                          ? 'Checking status…'
                          : 'Re-check order status'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // ── Standard actions ────────────────────────────────────
                  AppButton(
                    child: const Text('Copy Receipt'),
                    onPressed: () async {
                      final buffer = StringBuffer()
                        ..writeln('DataNaija Receipt')
                        ..writeln('Status: ${tx.status}')
                        ..writeln('Title: ${tx.title}')
                        ..writeln('Description: ${tx.subtitle}')
                        ..writeln('Phone: ${tx.phone}')
                        ..writeln('Amount: ${formatNaira(tx.amount)}')
                        ..writeln('Reference: ${tx.ref}')
                        ..writeln('Date: ${tx.date}');
                      await Clipboard.setData(
                          ClipboardData(text: buffer.toString()));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Receipt copied to clipboard')),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    child: const Text('Share Receipt'),
                    onPressed: () async {
                      final receipt = StringBuffer()
                        ..writeln('DataNaija Receipt')
                        ..writeln('Status: ${tx.status}')
                        ..writeln('Transaction: ${tx.title}')
                        ..writeln('Details: ${tx.subtitle}')
                        ..writeln('Recipient: ${tx.phone}')
                        ..writeln('Amount: ${formatNaira(tx.amount)}')
                        ..writeln('Reference: ${tx.ref}')
                        ..writeln('Date: ${tx.formattedDate}');
                      await Share.share(receipt.toString());
                    },
                  ),
                  const SizedBox(height: 10),
                  AppLinkButton(
                    fullWidth: true,
                    onPressed: () => _showReportDialog(context, tx),
                    child: const Text('Report Transaction'),
                  ),
                  const SizedBox(height: 10),
                  AppLinkButton(
                    fullWidth: true,
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.transactions);
                      }
                    },
                    child: const Text('Back'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReportDialog(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    const categories = <String>[
      'Data or airtime not received',
      'Incorrect transaction amount',
      'Unexpected wallet deduction',
      'Duplicate transaction',
      'Transaction stuck on pending',
      'Incorrect transaction status',
      'Other issue',
    ];
    String category = categories.first;
    final messageController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Report Transaction'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Problem category'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  items: categories
                      .map((item) => DropdownMenuItem(
                            value: item,
                            child: Text(item),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDlgState(() => category = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: messageController,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Additional explanation',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true) {
      messageController.dispose();
      return;
    }

    // Use the backend UUID when available; fall back to ref only as last resort.
    final id = transaction.serverId;
    if (id == null || id.isEmpty) {
      messageController.dispose();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'This transaction cannot be reported yet. Please try again after it has completed.')),
      );
      return;
    }

    try {
      final result = await ApiService().reportTransaction(
        transactionId: id,
        category: category,
        message: messageController.text.trim().isEmpty
            ? null
            : messageController.text.trim(),
      );
      messageController.dispose();
      if (!context.mounted) return;
      final report = result['report'] is Map
          ? Map<String, dynamic>.from(result['report'] as Map)
          : const <String, dynamic>{};
      final ticket = report['id']?.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ticket == null
                ? 'Report submitted successfully.'
                : 'Report submitted. Ticket: $ticket',
          ),
        ),
      );
    } on AppFailure catch (failure) {
      messageController.dispose();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
    } catch (_) {
      messageController.dispose();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not submit report. Try again.')),
      );
    }
  }

  Widget _kvRow(String label, String value, {Color? valueColor}) {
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
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor ?? kTextPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
