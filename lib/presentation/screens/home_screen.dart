import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/core/utils/url_launcher_helper.dart';
import 'package:data_naija_app/data/models/data_plan.dart';
import 'package:data_naija_app/data/models/network.dart';
import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/data/models/service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_logo.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/service_tile.dart';
import 'package:data_naija_app/presentation/widgets/transaction_item.dart';
import 'package:data_naija_app/presentation/widgets/wallet_card.dart';
import 'package:flutter/material.dart';

/// Home screen — greeting, wallet, quick actions, popular bundles, recent transactions.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with AppStateListener<HomeScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  Map<String, dynamic>? _profile;
  int? _walletBalance;
  String? _profileError;
  String? _walletError;
  List<TransactionModel> _recentTransactions = const [];
  bool _transactionsLoading = true;
  String? _transactionsError;
  List<_FeaturedBundle> _featuredBundles = const [];
  bool _catalogueLoading = true;
  String? _catalogueError;
  int? _activeAutoBuyCount;
  String? _autoBuyError;
  int? _referralBonus;
  String? _referralError;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _loadHome();
  }

  Future<void> _loadHome() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _profile = null;
      _walletBalance = null;
      _profileError = null;
      _walletError = null;
      _recentTransactions = const [];
      _transactionsLoading = true;
      _transactionsError = null;
      _featuredBundles = const [];
      _catalogueLoading = true;
      _catalogueError = null;
      _activeAutoBuyCount = null;
      _autoBuyError = null;
      _referralBonus = null;
      _referralError = null;
    });

    await Future.wait([
      _loadProfile(),
      _loadWallet(),
      _loadRecentTransactions(),
      _loadFeaturedBundles(),
      _loadAutoBuyStatus(),
      _loadReferralStatus(),
    ]);

    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _loadProfile() async {
    try {
      final response = await _api.getCurrentUser();
      final user = response['user'];
      if (user is! Map) throw const AppFailure.invalidResponse();
      final profile = Map<String, dynamic>.from(user);
      if (mounted) {
        setState(() {
          _profile = profile;
          appStore.setKycVerified(profile['kycVerified'] == true);
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _profileError = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _profileError = 'Could not load your profile.');
      }
    }
  }

  Future<void> _loadWallet() async {
    try {
      final wallet = await _api.getWalletBalance();
      final balance = wallet['balance'];
      if (balance is! num) throw const AppFailure.invalidResponse();
      final currentBalance = balance.toInt();
      if (mounted) {
        setState(() {
          _walletBalance = currentBalance;
          appRepository.syncBackendWalletAndTransaction(
            newBalance: currentBalance,
          );
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _walletError = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _walletError = 'Could not load your wallet balance.');
      }
    }
  }

  Future<void> _loadRecentTransactions() async {
    try {
      final rows = await _api.getTransactions(take: 3);
      final transactions = rows
          .map((row) => TransactionModel.fromBackend(
                Map<String, dynamic>.from(row as Map),
              ))
          .toList();
      if (mounted) {
        setState(() {
          _recentTransactions = transactions;
          _transactionsLoading = false;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() {
          _transactionsError = failure.message;
          _transactionsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _transactionsError = 'Could not load recent transactions.';
          _transactionsLoading = false;
        });
      }
    }
  }

  Future<void> _loadFeaturedBundles() async {
    try {
      final rows = await _api.getNetworks();
      final networks = rows
          .map((row) => NetworkModel.fromBackend(
                Map<String, dynamic>.from(row as Map),
              ))
          .toList();
      final bundles = <_FeaturedBundle>[];
      for (final network in networks) {
        final plans = await _api.getDataPlans(network.name);
        final availablePlans = plans
            .map(
              (row) => DataPlanModel.fromBackend(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .where((plan) => plan.available)
            .toList();
        if (availablePlans.isEmpty) continue;
        final plan = availablePlans.first;
        bundles.add(_FeaturedBundle(network: network, plan: plan));
      }
      if (mounted) {
        setState(() {
          _featuredBundles = bundles;
          _catalogueLoading = false;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() {
          _catalogueError = failure.message;
          _catalogueLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _catalogueError = 'Could not load current data bundles.';
          _catalogueLoading = false;
        });
      }
    }
  }

  Future<void> _loadAutoBuyStatus() async {
    try {
      final schedules = await _api.getAutoBuySchedules();
      final active = schedules.where((entry) {
        if (entry is! Map) return false;
        return entry['status'] == 'Active';
      }).length;
      if (mounted) setState(() => _activeAutoBuyCount = active);
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _autoBuyError = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _autoBuyError = 'Could not load Auto-Buy status.');
      }
    }
  }

  Future<void> _loadReferralStatus() async {
    try {
      final referral = await _api.getReferralInformation();
      final bonus = referral['referralBonus'];
      if (bonus is! num) throw const AppFailure.invalidResponse();
      if (mounted) setState(() => _referralBonus = bonus.toInt());
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _referralError = failure.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _referralError = 'Could not load referral information.',
        );
      }
    }
  }

  String get _referralLabel {
    if (_referralBonus != null) {
      return 'Referral · ${formatNairaWhole(_referralBonus!)}';
    }
    return _referralError == null ? 'Referral' : 'Referral unavailable';
  }

  String get _customerFirstName {
    final name = _profile?['fullName'];
    if (name is! String || name.trim().isEmpty) return 'there';
    return name.trim().split(RegExp(r'\s+')).first;
  }

  String get _customerInitials {
    final name = _profile?['fullName'];
    if (name is! String || name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  String get _timeGreeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 17) return 'Good afternoon!';
    return 'Good evening!';
  }

  @override
  Widget build(BuildContext context) {
    final recentTransactions = _recentTransactions;

    return Scaffold(
      backgroundColor: kHomeBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadHome,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(kPagePadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const AppLogo(size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hello, $_customerFirstName',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: kTextPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _profileError == null
                                          ? _timeGreeting
                                          : 'Profile unavailable',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: kTextMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      tooltip: 'Notifications',
                                      onPressed: () => Navigator.of(context)
                                          .pushNamed(AppRoutes.notifications),
                                      icon: const Icon(
                                        Icons.notifications_none,
                                        size: 22,
                                        color: kTextPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: () => Navigator.of(context)
                                        .pushNamed(AppRoutes.profile),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: const BoxDecoration(
                                        color: kAccent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          _customerInitials,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          // Wallet card
                          WalletCard(
                            balance: _walletBalance ?? 0,
                            hideBalance: appStore.balanceHidden,
                            balanceLoading:
                                _walletBalance == null && _walletError == null,
                            balanceError: _walletError,
                            onToggleVisibility:
                                appStore.toggleBalanceVisibility,
                            onFund: () {
                              Navigator.of(context)
                                  .pushNamed(AppRoutes.fundWallet);
                            },
                            onReferral: () {
                              Navigator.of(context)
                                  .pushNamed(AppRoutes.referral);
                            },
                            referralLabel: _referralLabel,
                          ),
                          const SizedBox(height: 14),
                          _virtualAccounts(),
                          const SizedBox(height: 14),
                          // KYC nudge
                          if (_profile != null &&
                              _profile?['kycVerified'] != true) ...[
                            GestureDetector(
                              onTap: () => Navigator.of(context)
                                  .pushNamed(AppRoutes.kyc),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    width: 1,
                                    color: const Color(0xFFF3DFA8),
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  color: const Color(0xFFFFF8E6),
                                ),
                                child: const Text(
                                  'Verify your identity to complete KYC ›',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF5A4A12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Quick actions
                          Row(
                            children: [
                              _quickAction(
                                icon: const Icon(
                                  Icons.data_usage,
                                  size: 22,
                                  color: kAccent,
                                ),
                                label: 'Buy Data',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.buyData),
                              ),
                              _quickAction(
                                icon: const Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 22,
                                  color: kAccent,
                                ),
                                label: 'Wallet',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.wallet),
                              ),
                              _quickAction(
                                icon: const Icon(
                                  Icons.receipt_long,
                                  size: 22,
                                  color: kAccent,
                                ),
                                label: 'Transactions',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.transactions),
                              ),
                              _quickAction(
                                icon: const Icon(
                                  Icons.help_outline,
                                  size: 22,
                                  color: kAccent,
                                ),
                                label: 'Help',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.help),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          // Auto-Buy and identity verification
                          _autoBuyAndVerifyRow(),
                          const SizedBox(height: 18),
                          // Services grid
                          const Text(
                            'Services',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: kTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _servicesGrid(),
                          const SizedBox(height: 14),
                          // Popular bundles
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Popular Data Bundles',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: kTextPrimary,
                                  ),
                                ),
                              ),
                              AppLinkButton(
                                child: const Text('See All'),
                                onPressed: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.buyData),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: _catalogueContent(),
                          ),
                          const SizedBox(height: 14),
                          // Recent transactions
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Recent Transactions',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: kTextPrimary,
                                  ),
                                ),
                              ),
                              AppLinkButton(
                                child: const Text('See All'),
                                onPressed: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.transactions),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AppCard(
                            padding: const EdgeInsets.all(0),
                            margin: const EdgeInsets.only(bottom: kPagePadding),
                            child: _transactionsContent(recentTransactions),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom nav
                _buildBottomNav(),
              ],
            ),
            // Support FAB (`.fab` in the prototype, shown on Home only).
            Positioned(
              right: 16,
              bottom: 88,
              child: _supportFab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _catalogueContent() {
    if (_catalogueLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: CircularProgressIndicator(),
      );
    }
    if (_catalogueError != null) {
      return Text(
        _catalogueError!,
        style: const TextStyle(color: kTextMuted, fontSize: 13),
      );
    }
    if (_featuredBundles.isEmpty) {
      return const Text(
        'No data bundles are available right now.',
        style: TextStyle(color: kTextMuted, fontSize: 13),
      );
    }
    return Row(
      children: [
        for (final bundle in _featuredBundles) _popularBundleCard(bundle),
      ],
    );
  }

  Widget _transactionsContent(List<TransactionModel> transactions) {
    if (_transactionsLoading) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_transactionsError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _transactionsError!,
          style: const TextStyle(fontSize: 13, color: kTextMuted),
        ),
      );
    }
    if (transactions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'No transactions yet.',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: kTextMuted,
          ),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < transactions.length; i++) ...[
          TransactionItem(
            transaction: transactions[i],
            onTap: () {
              Navigator.of(context).pushNamed(
                AppRoutes.transactionDetail,
                arguments: transactions[i],
              );
            },
          ),
          if (i < transactions.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }

  Widget _virtualAccounts() {
    return AppCard(
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_outlined,
            color: kTextMuted,
            size: 24,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bank transfer accounts unavailable',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kTextPrimary,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your virtual account details are not available yet.',
                  style: TextStyle(fontSize: 12, color: kTextMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The WhatsApp support shortcut shown over the Home content.
  Widget _supportFab() {
    return Material(
      color: kAccent,
      shape: const CircleBorder(),
      elevation: 6,
      shadowColor: const Color(0x4D10231A),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () async {
          final ok = await UrlLauncher.contactSupport();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                ok
                    ? 'Opening WhatsApp support...'
                    : 'Could not open WhatsApp. Check the installed apps.',
              ),
            ),
          );
        },
        child: const SizedBox(
          width: 52,
          height: 52,
          child: Icon(
            Icons.chat_bubble_outline,
            size: 24,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  /// Auto-Buy and Verify Account shortcuts, shown side by side.
  Widget _autoBuyAndVerifyRow() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _homeActionCard(
              leading: const AppLogo(size: 40),
              title: 'Auto-Buy',
              subtitle: _autoBuyError ??
                  (_activeAutoBuyCount == null
                      ? 'Loading schedules…'
                      : _activeAutoBuyCount == 0
                          ? 'No active schedules'
                          : '$_activeAutoBuyCount active schedule'
                              '${_activeAutoBuyCount == 1 ? '' : 's'}'),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.autoBuyList),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _homeActionCard(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4EC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 21,
                  color: kAccent,
                ),
              ),
              title: 'Verify Account',
              subtitle: _profile == null
                  ? (_profileError ?? 'Loading verification status…')
                  : _profile?['kycVerified'] == true
                      ? 'Verified'
                      : 'NIN or BVN',
              onTap: () => Navigator.of(context).pushNamed(AppRoutes.kyc),
            ),
          ),
        ],
      ),
    );
  }

  /// A compact, tappable home shortcut with an icon, title and subtitle.
  Widget _homeActionCard({
    required Widget leading,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: kSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(width: 1.0, color: kCardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  leading,
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: kTextMuted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: kTextPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: kTextMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAction({
    required Widget icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4EC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(child: icon),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: kAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _servicesGrid() {
    final items = [
      ServiceTile(
        label: 'Data',
        icon: Icons.data_usage,
        iconBackground: const Color(0xFFE6F4EC),
        iconColor: kAccent,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.buyData),
      ),
      ServiceTile(
        label: ServiceKind.airtime.tileLabel,
        icon: ServiceKind.airtime.icon,
        iconBackground: const Color(0xFFFDE4E1),
        iconColor: const Color(0xFFB42318),
        onTap: () => _openService(ServiceKind.airtime),
      ),
      ServiceTile(
        label: ServiceKind.cable.tileLabel,
        icon: ServiceKind.cable.icon,
        iconBackground: const Color(0xFFEDE9FE),
        iconColor: const Color(0xFF6D28D9),
        onTap: () => _openService(ServiceKind.cable),
      ),
      ServiceTile(
        label: ServiceKind.electricity.tileLabel,
        icon: ServiceKind.electricity.icon,
        iconBackground: const Color(0xFFFFF1D6),
        iconColor: const Color(0xFF8A5A00),
        onTap: () => _openService(ServiceKind.electricity),
      ),
      ServiceTile(
        label: ServiceKind.bulkSms.tileLabel,
        icon: ServiceKind.bulkSms.icon,
        iconBackground: const Color(0xFFE0F2FE),
        iconColor: const Color(0xFF0369A1),
        onTap: () => _openService(ServiceKind.bulkSms),
      ),
      ServiceTile(
        label: ServiceKind.eduPin.tileLabel,
        icon: ServiceKind.eduPin.icon,
        iconBackground: const Color(0xFFCCFBF1),
        iconColor: const Color(0xFF0F766E),
        onTap: () => _openService(ServiceKind.eduPin),
      ),
      ServiceTile(
        label: ServiceKind.rechargePin.tileLabel,
        icon: ServiceKind.rechargePin.icon,
        iconBackground: const Color(0xFFE0E7FF),
        iconColor: const Color(0xFF3730A3),
        onTap: () => _openService(ServiceKind.rechargePin),
      ),
      ServiceTile(
        label: ServiceKind.swarp.tileLabel,
        icon: ServiceKind.swarp.icon,
        iconBackground: const Color(0xFFDCFCE7),
        iconColor: const Color(0xFF166534),
        onTap: () => _openService(ServiceKind.swarp),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Four columns fit a normal phone. Narrow screens use three so the
        // labels (especially "Recharge Pin") are not squeezed.
        final columns = constraints.maxWidth < 340 ? 3 : 4;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 112,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemBuilder: (context, i) => items[i],
        );
      },
    );
  }

  void _openService(ServiceKind kind) {
    Navigator.of(context).pushNamed(
      AppRoutes.servicePurchase,
      arguments: kind,
    );
  }

  Widget _popularBundleCard(_FeaturedBundle bundle) {
    final net = bundle.network;
    final plan = bundle.plan;
    return Container(
      width: 104,
      margin: const EdgeInsets.only(right: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: net.bgColor,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                net.abbreviation,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: net.fgColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            net.name,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kTextPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            plan.gb,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: kTextPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            '₦${plan.price}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0B7A4B),
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            plan.days,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: kTextMuted,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    // A fixed height would clip the labels when the customer increases the
    // system text size (or uses a font with taller metrics). The bar keeps
    // its 72px minimum height but is free to grow with its contents.
    return Container(
      constraints: const BoxConstraints(minHeight: kNavBarHeight),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        color: kSurface,
        border: Border(top: BorderSide(width: 1.0, color: kBorderLight)),
      ),
      child: Row(
        children: [
          _navItem(0, Icons.home, 'Home', AppRoutes.home),
          _navItem(1, Icons.data_usage, 'Data', AppRoutes.buyData),
          _navItem(
              2, Icons.receipt_long, 'Transactions', AppRoutes.transactions),
          _navItem(3, Icons.person, 'Profile', AppRoutes.profile),
        ],
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label, String route) {
    final isActive = index == 0;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (isActive) return;
          Navigator.of(context).pushNamed(route);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isActive ? Theme.of(context).primaryColor : kTextMuted,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isActive ? Theme.of(context).primaryColor : kTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedBundle {
  const _FeaturedBundle({required this.network, required this.plan});

  final NetworkModel network;
  final DataPlanModel plan;
}
