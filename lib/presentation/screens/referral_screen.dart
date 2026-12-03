import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  String? _code;
  int? _bonus;
  List<Map<String, dynamic>> _friends = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.getReferralInformation();
      final code = result['referralCode'];
      final bonus = result['referralBonus'];
      final friends = result['friends'];
      if (code is! String || bonus is! num || friends is! List) {
        throw const AppFailure.invalidResponse();
      }
      final rows = friends
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _code = code;
        _bonus = bonus.toInt();
        _friends = rows;
        _loading = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error =
            failure.isOffline ? AppFailure.noInternetMessage : failure.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load referral information. Please try again.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                          .pushReplacementNamed(AppRoutes.profile);
                    }
                  },
                ),
                const SizedBox(width: 8),
                const Text(
                  'Referral',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(kPagePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              AppButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (_loading) return const Center(child: CircularProgressIndicator());

    final code = _code!;
    final bonus = _bonus!;
    return ListView(
      padding: const EdgeInsets.all(kPagePadding),
      children: [
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Referral bonus',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: kTextMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatNaira(bonus),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: kTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'This balance is provided by the server. Moving referral '
                'bonus to the wallet is not currently supported.',
                style: TextStyle(
                  fontSize: 13,
                  color: kTextMuted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Your referral code'),
        const SizedBox(height: 6),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  code,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: kTextPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Referral code copied.')),
                  );
                },
                child: const Text('Copy'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppButton(
          onPressed: () => _shareCode(code),
          child: const Text('Invite a friend'),
        ),
        const SizedBox(height: 20),
        const Text(
          'Referrals',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: kTextPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (_friends.isEmpty)
          const AppCard(
            padding: EdgeInsets.all(16),
            child: Text(
              'No referrals yet.',
              style: TextStyle(color: kTextMuted),
            ),
          )
        else
          ..._friends.map(_friendCard),
      ],
    );
  }

  Widget _friendCard(Map<String, dynamic> friend) {
    final name = friend['name'] as String? ?? 'Referral';
    final status = friend['status'] as String? ?? 'Unknown';
    final earned = (friend['earned'] as num?)?.toInt() ?? 0;
    final initials = name.trim().isEmpty
        ? 'R'
        : name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((part) => part.substring(0, 1).toUpperCase())
            .join();
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFE6F4EC),
            child: Text(
              initials,
              style: const TextStyle(color: kAccent),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(status, style: const TextStyle(color: kTextMuted)),
              ],
            ),
          ),
          Text('+${formatNaira(earned)}'),
        ],
      ),
    );
  }

  Future<void> _shareCode(String code) async {
    final message = 'Join me on DataNaija. Use my referral code $code.';
    final uri =
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invite message copied to clipboard.')),
      );
    }
  }
}
