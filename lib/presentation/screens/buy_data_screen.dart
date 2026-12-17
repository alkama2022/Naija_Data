import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/phone_validator.dart';
import 'package:data_naija_app/data/models/network.dart';
import 'package:data_naija_app/data/models/saved_phone.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_input.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

final List<NetworkModel> _defaultNetworks = const [
  NetworkModel(
      name: 'MTN',
      abbreviation: 'MTN',
      bgColor: Color(0xFF0A7A4C),
      fgColor: Colors.white),
  NetworkModel(
      name: 'Airtel',
      abbreviation: 'Ai',
      bgColor: Color(0xFFE40000),
      fgColor: Colors.white),
  NetworkModel(
      name: 'Glo',
      abbreviation: 'glo',
      bgColor: Color(0xFF17A34A),
      fgColor: Colors.white),
  NetworkModel(
      name: '9mobile',
      abbreviation: '9m',
      bgColor: Color(0xFF1F2937),
      fgColor: Color(0xFFB7F34A)),
];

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
  List<SavedPhone> _savedPhones = const [];
  bool _loadingNetworks = true;
  String? _networkError;

  @override
  void initState() {
    super.initState();
    _loadNetworks();
    _loadSavedPhones();
    if (isValidNigerianPhone(appStore.phone)) {
      _phoneController.text = appStore.phone;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool get _canProceed =>
      _networks.isNotEmpty &&
      appStore.selectedNetwork.isNotEmpty &&
      isValidNigerianPhone(_phoneController.text);

  Future<void> _loadNetworks() async {
    setState(() {
      _loadingNetworks = true;
      _networkError = null;
    });
    try {
      final rows = await _api.getNetworks();
      final networks = rows
          .map((row) =>
              NetworkModel.fromBackend(Map<String, dynamic>.from(row as Map)))
          .where((network) => network.name.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _networks = networks.isNotEmpty ? networks : _defaultNetworks;
        if (_networks.isNotEmpty &&
            !_networks
                .any((network) => network.name == appStore.selectedNetwork)) {
          appStore.setSelectedNetwork(_networks.first.name);
        }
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

  Future<void> _loadSavedPhones() async {
    try {
      final phones = await _api.getSavedPhones();
      if (!mounted) return;
      setState(() {
        _savedPhones = phones
            .map(
                (phone) => SavedPhone.fromMap(Map<String, dynamic>.from(phone)))
            .toList();
      });
    } catch (_) {
      if (mounted) setState(() => _savedPhones = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final networks = _networks.isNotEmpty ? _networks : _defaultNetworks;
    final selected =
        networks.where((network) => network.name == appStore.selectedNetwork);
    final selectedNetwork =
        selected.isNotEmpty ? selected.first : networks.first;

    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        title: const Text('Buy Data'),
        backgroundColor: kBackground,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kPagePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select Network',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (_loadingNetworks)
                const Center(child: CircularProgressIndicator())
              else if (_networkError != null)
                Text(_networkError!, style: const TextStyle(color: kTextMuted))
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: networks.map((network) {
                    final isSelected = network.name == selectedNetwork.name;
                    return ChoiceChip(
                      label: Text(network.name),
                      selected: isSelected,
                      avatar: CircleAvatar(
                        backgroundColor: network.bgColor,
                        child: Text(network.abbreviation,
                            style: TextStyle(
                                color: network.fgColor, fontSize: 10)),
                      ),
                      onSelected: (_) =>
                          appStore.setSelectedNetwork(network.name),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 20),
              const Text('Recipient phone',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              AppInput(
                label: 'Phone Number',
                hint: 'Enter phone number',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                onChanged: (_) => setState(() {}),
              ),
              if (_phoneController.text.isNotEmpty &&
                  !isValidNigerianPhone(_phoneController.text))
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Enter a valid 11-digit Nigerian mobile number',
                      style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
              if (_savedPhones.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Saved numbers',
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _savedPhones.map((phone) {
                    final isSelected = _phoneController.text == phone.phone;
                    return FilterChip(
                      label: Text('${phone.label}  ${phone.formattedPhone}'),
                      selected: isSelected,
                      showCheckmark: true,
                      onSelected: (_) {
                        setState(() => _phoneController.text = phone.phone);
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 24),
              AppButton(
                onPressed: _canProceed
                    ? () {
                        appStore.setPhone(_phoneController.text);
                        Navigator.of(context).pushNamed(AppRoutes.selectBundle);
                      }
                    : null,
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
