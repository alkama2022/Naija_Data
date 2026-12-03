import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/models/data_plan.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/data/mock/mock_data.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_link_button.dart';
import 'package:data_naija_app/presentation/widgets/app_state_listener.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Select Data Bundle screen — Step 2: choose data type and plan.
class SelectBundleScreen extends StatefulWidget {
  const SelectBundleScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<SelectBundleScreen> createState() => _SelectBundleScreenState();
}

class _SelectBundleScreenState extends State<SelectBundleScreen>
    with AppStateListener<SelectBundleScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  List<DataPlanModel> _plans = const [];
  bool _loading = true;
  String? _error;

  List<String> get _types =>
      _plans.map((plan) => plan.type).whereType<String>().toSet().toList();

  List<DataPlanModel> get _selectedPlans =>
      _plans.where((plan) => plan.type == appStore.dataType).toList();

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  Future<void> _loadPlans() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _api.getDataPlans(appStore.selectedNetwork);
      final plans = rows
          .map((row) => DataPlanModel.fromBackend(
                Map<String, dynamic>.from(row as Map),
              ))
          .where((plan) => plan.available)
          .toList();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _loading = false;
        if (plans.isEmpty) return;
        final types = _types;
        if (!types.contains(appStore.dataType)) {
          appStore.setDataType(types.first);
        }
        final selected = plans.where((plan) =>
            plan.id == appStore.selectedPlanId &&
            plan.type == appStore.dataType);
        if (selected.isEmpty) {
          _selectPlan(
              plans.firstWhere((plan) => plan.type == appStore.dataType));
        }
      });
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load data plans. Please try again.';
        _loading = false;
      });
    }
  }

  void _selectPlan(DataPlanModel plan) {
    appStore.selectPlan(
      plan.gb,
      plan.days,
      plan.price,
      planId: plan.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final net = MockData.networks.firstWhere(
      (n) => n.name == appStore.selectedNetwork,
    );
    final description = MockData.dataTypes[appStore.dataType]?.description ??
        'Choose an available bundle for your selected network.';

    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                BackButton(
                  onPressed: () => Navigator.of(context)
                      .pushReplacementNamed(AppRoutes.buyData),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Select Data Bundle',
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
                    const SizedBox(width: 8),
                    Text(
                      net.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: kTextPrimary,
                      ),
                    ),
                  ],
                ),
                AppLinkButton(
                  child: const Text('Change'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Choose data type',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: kTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _types.length,
                itemBuilder: (context, i) {
                  final typeName = _types[i];
                  final isSelected = typeName == appStore.dataType;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: () {
                        appStore.setDataType(typeName);
                        final plans =
                            _plans.where((plan) => plan.type == typeName);
                        if (plans.isNotEmpty) _selectPlan(plans.first);
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          border: Border.all(
                            width: 1.5,
                            color: isSelected
                                ? Theme.of(context).primaryColor
                                : kBorderMedium,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          color: isSelected
                              ? Theme.of(context)
                                  .primaryColor
                                  .withValues(alpha: 0.1)
                              : kBackground,
                        ),
                        child: Center(
                          child: Text(
                            typeName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Theme.of(context).primaryColor
                                  : kTextPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: kTextMuted,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: kTextMuted),
                              ),
                              const SizedBox(height: 12),
                              AppButton(
                                onPressed: _loadPlans,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : _selectedPlans.isEmpty
                          ? const Center(
                              child: Text(
                                'No plans are currently available for this network.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: kTextMuted),
                              ),
                            )
                          : ListView.builder(
                              itemCount: _selectedPlans.length,
                              itemBuilder: (context, i) {
                                final plan = _selectedPlans[i];
                                final isSelected = plan.id != null
                                    ? appStore.selectedPlanId == plan.id
                                    : appStore.selectedGb == plan.gb &&
                                        appStore.selectedDays == plan.days &&
                                        appStore.selectedPrice == plan.price;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 4),
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(minHeight: 56),
                                    child: ElevatedButton(
                                      onPressed: () {
                                        _selectPlan(plan);
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isSelected
                                            ? Theme.of(context).primaryColor
                                            : kSurface,
                                        foregroundColor: isSelected
                                            ? kTextOnAccent
                                            : kTextPrimary,
                                        elevation: 0,
                                        side: isSelected
                                            ? null
                                            : const BorderSide(
                                                width: 1.5,
                                                color: kBorderMedium),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        alignment: Alignment.centerLeft,
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 90,
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  plan.gb,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                Text(
                                                  plan.days,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: kTextMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Spacer(),
                                          Flexible(
                                            child: Text(
                                              formatNaira(plan.price),
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF0B7A4B),
                                              ),
                                            ),
                                          ),
                                          if (plan.isHot) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFFF1D6),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: const Text(
                                                'Today only',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF8A5A00),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.all(kPagePadding),
              child: AppButton(
                onPressed:
                    !_loading && _error == null && _selectedPlans.isNotEmpty
                        ? () {
                            Navigator.of(context)
                                .pushNamed(AppRoutes.reviewPurchase);
                          }
                        : null,
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
