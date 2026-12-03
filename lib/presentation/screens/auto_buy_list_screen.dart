import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/data/models/auto_buy_schedule.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_logo.dart';
import 'package:data_naija_app/presentation/widgets/auto_buy_card.dart';
import 'package:flutter/material.dart';

/// Auto-Buy management screen.
///
/// Lists every rule the customer created with the actions they can take on
/// each one: pause, resume, edit and delete.
class AutoBuyListScreen extends StatefulWidget {
  const AutoBuyListScreen({super.key});

  @override
  State<AutoBuyListScreen> createState() => _AutoBuyListScreenState();
}

class _AutoBuyListScreenState extends State<AutoBuyListScreen> {
  final ApiService _api = ApiService();
  List<AutoBuySchedule> _schedules = const [];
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
      final schedules = (await _api.getAutoBuySchedules())
          .map(
            (row) => AutoBuySchedule.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _schedules = schedules;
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
        _error = 'Could not load Auto-Buy schedules. Please try again.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kHomeBackground,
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
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.home,
                        (route) => route.isFirst,
                      );
                    }
                  },
                ),
                const SizedBox(width: 8),
                const AppLogo(size: 32),
                const SizedBox(width: 8),
                const Text(
                  'Auto-Buy',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kPagePadding),
              child: AppButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.autoBuySetup),
                child: const Text('New Auto-Buy'),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _loading && _schedules.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(kPagePadding),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 16),
                                AppButton(
                                  onPressed: _load,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _schedules.isEmpty
                          ? _emptyState()
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kPagePadding,
                                ),
                                itemCount: _schedules.length,
                                itemBuilder: (context, i) {
                                  final schedule = _schedules[i];
                                  return AutoBuyCard(
                                    schedule: schedule,
                                    onTap: () => _openDetail(schedule),
                                    onPause: () =>
                                        _toggle(schedule, pause: true),
                                    onResume: () =>
                                        _toggle(schedule, pause: false),
                                    onEdit: () => _edit(schedule),
                                    onDelete: () => _confirmDelete(schedule),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: Color(0xFFE6F4EC),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.autorenew,
                size: 34,
                color: kAccent,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Auto-Buy schedules yet',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: kTextPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Set up a rule and we will buy your data for you on the '
              'schedule you choose.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: kTextMuted,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(AutoBuySchedule schedule) {
    Navigator.of(context).pushNamed(
      AppRoutes.autoBuyDetail,
      arguments: schedule.id,
    );
  }

  void _edit(AutoBuySchedule schedule) {
    Navigator.of(context).pushNamed(
      AppRoutes.autoBuySetup,
      arguments: schedule,
    );
  }

  Future<void> _toggle(
    AutoBuySchedule schedule, {
    required bool pause,
  }) async {
    if (!pause) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Resume Auto-Buy?'),
          content: const Text(
            'This will authorise future automatic purchases from your wallet '
            'on the saved schedule.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Resume'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await _api.updateAutoBuySchedule(schedule.id, {
        'status': pause ? 'Paused' : 'Active',
        if (!pause) 'consent': true,
      });
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pause ? 'Auto-Buy paused.' : 'Auto-Buy resumed.'),
        ),
      );
    } on AppFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update Auto-Buy.')),
        );
      }
    }
  }

  Future<void> _confirmDelete(AutoBuySchedule schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kBorderRadiusCard),
        ),
        title: const Text(
          'Delete Auto-Buy?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: kTextPrimary,
          ),
        ),
        content: const Text(
          'This schedule will be removed and no more automatic purchases '
          'will be made.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: kTextMuted,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFF9B1C12)),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await _api.deleteAutoBuySchedule(schedule.id);
      await _load();
    } on AppFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete Auto-Buy.')),
        );
      }
    }
  }
}
