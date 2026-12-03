import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/phone_validator.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/models/network.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/network_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Buy Data screen — Step 1: select network and enter phone number.
class BuyDataScreen extends StatefulWidget {
  const BuyDataScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<BuyDataScreen> createState() => _BuyDataScreenState();
}

class _BuyDataScreenState extends State<BuyDataScreen>
    with AppStateListener<BuyDataScreen> {
  final _phoneController = TextEditingController();
  late final ApiService _api = widget.apiService ?? ApiService();
  List<NetworkModel> _networks = const [];
  bool _loadingNetworks = true;
  String? _networkError;

  @override
  void initState() {
    super.initState();
    _loadNetworks();
    // Start from the number the customer signed in with, when it is valid.
    if (isValidNigerianPhone(appStore.phone)) {
      _phoneController.text = appStore.phone;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool get _canProceed {
    return _networks.isNotEmpty && isValidNigerianPhone(_phoneController.text);
  }

  Future<void> _loadNetworks() async {
    setState(() {
      _loadingNetworks = true;
      _networkError = null;
    });
    try {
      final rows = await _api.getNetworks();
      final networks = rows
          .map((row) => NetworkModel.fromBackend(
                Map<String, dynamic>.from(row as Map),
              ))
          .where((network) => network.name.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _networks = networks;
        if (networks.isNotEmpty &&
            !networks
                .any((network) => network.name == appStore.selectedNetwork)) {
          appStore.setSelectedNetwork(networks.first.name);
        }
        _networkError = networks.isEmpty
            ? 'No mobile networks are currently available.'
            : null;
        _loadingNetworks = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _networkError = failure.message;
        _loadingNetworks = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _networkError = 'Could not load mobile networks. Please try again.';
        _loadingNetworks = false;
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
                          .pushReplacementNamed(AppRoutes.home);
                    }
                  },
                ),
                const SizedBox(width: 8),
                const Text(
                  'Buy Data',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: kPagePadding),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 26),
                    // Stepper
                    Row(
                      children: [
                        _stepDot(1, true),
                        _stepLine(),
                        _stepDot(2, false),
                        _stepLine(),
                        _stepDot(3, false),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Select Network',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: kTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 110,
                      child: _loadingNetworks
                          ? const Center(child: CircularProgressIndicator())
                          : _networkError != null
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _networkError!,
                                        textAlign: TextAlign.center,
                                        style:
                                            const TextStyle(color: kTextMuted),
                                      ),
                                      TextButton(
                                        onPressed: _loadNetworks,
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _networks.length,
                                  itemBuilder: (context, i) {
                                    final net = _networks[i];
                                    final isSelected =
                                        net.name == appStore.selectedNetwork;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 10),
                                      child: NetworkChip(
                                        network: net.name,
                                        color: net.bgColor,
                                        textColor: net.fgColor,
                                        abbreviation: net.abbreviation,
                                        isSelected: isSelected,
                                        onTap: () {
                                          appStore.setSelectedNetwork(net.name);
                                        },
                                      ),
                                    );
                                  },
                                ),
                    ),
                    const SizedBox(height: 18),
                    AppInput(
                      controller: _phoneController,
                      label: 'Phone Number',
                      hint: 'Enter phone number',
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'e.g. 08012345678',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: kTextMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(kPagePadding),
              child: AppButton(
                onPressed: _canProceed
                    ? () {
                        appStore.setPhone(_phoneController.text);
                        Navigator.of(context).pushNamed(AppRoutes.selectBundle);
                      }
                    : null,
                child: const Text('Next'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepDot(int number, bool active) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color:
            active ? Theme.of(context).primaryColor : const Color(0xFFE3EAE6),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          number.toString(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : kTextMuted,
          ),
        ),
      ),
    );
  }

  Widget _stepLine() {
    return Expanded(
      child: Container(
        height: 2,
        color: const Color(0xFFE3EAE6),
        margin: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}
