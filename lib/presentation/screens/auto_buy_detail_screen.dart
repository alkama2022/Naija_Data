import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/currency_formatter.dart';
// MockData import removed — network colours resolved locally.
import 'package:data_naija_app/data/models/auto_buy_execution.dart';
import 'package:data_naija_app/data/models/auto_buy_schedule.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/auto_buy_card.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_logo.dart';
import 'package:data_naija_app/presentation/widgets/pill_badge.dart';
import 'package:flutter/material.dart';

/// Auto-Buy rule details.
///
/// Shows the full rule, when the next purchase happens and the history of
/// every automatic purchase that was attempted.
class AutoBuyDetailScreen extends StatefulWidget {
  const AutoBuyDetailScreen({super.key, required this.scheduleId});

  /// The id of the rule to show.
  final String scheduleId;

  @override
  State<AutoBuyDetailScreen> createState() => _AutoBuyDetailScreenState();
}

class _AutoBuyDetailScreenState extends State<AutoBuyDetailScreen> {
  final ApiService _api = ApiService();
  AutoBuySchedule? _schedule;
  List<AutoBuyExecution> _executions = const [];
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
      final result = await _api.getAutoBuySchedule(widget.scheduleId);
      final scheduleData = result['schedule'];
      final executionsData = result['executions'];
      if (scheduleData is! Map || executionsData is! List) {
        throw const AppFailure.invalidResponse();
      }
      final schedule = AutoBuySchedule.fromJson(
        Map<String, dynamic>.from(scheduleData),
      );
      final executions = executionsData
          .map(
            (row) => AutoBuyExecution.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _schedule = schedule;
        _executions = executions;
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
        _error = 'Could not load this Auto-Buy schedule.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;

    if (_loading) {
      return const Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: kBackground,
        body: SafeArea(
          child: Center(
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
          ),
        ),
      );
    }
    if (schedule == null) {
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
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.autoBuyList,
                          (route) =>
                              route.settings.name == AppRoutes.autoBuyList ||
                              route.isFirst,
                        );
                      }
                    },
                  ),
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
              const Expanded(
                child: Center(
                  child: Text(
                    'This schedule no longer exists.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: kTextMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final executions = _executions;
    final networkColor = AutoBuyCard.networkBgColor(schedule.network);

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
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.autoBuyList,
                        (route) =>
                            route.settings.name == AppRoutes.autoBuyList ||
                            route.isFirst,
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
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: kPagePadding),
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: networkColor,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  schedule.network.length >= 2 ? schedule.network.substring(0, 2).toUpperCase() : schedule.network.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${schedule.planGb} · ${schedule.planDays}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: kTextPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${schedule.network} · ${schedule.phone}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: kTextMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PillBadge(
                              status: schedule.isActive ? 'Active' : 'Paused',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        _row('Schedule', schedule.summary),
                        _row('Price', formatNaira(schedule.price)),
                        _row('Number', schedule.phone),
                        _row(
                          'Next purchase',
                          schedule.isActive ? schedule.nextRunLabel : 'Paused',
                        ),
                        _row(
                          'Last purchase',
                          schedule.lastRunLabel ?? 'Not yet',
                        ),
                        _row('Time zone', 'Africa/Lagos (WAT)'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Purchase history',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: kTextPrimary,
                          ),
                        ),
                      ),
                      if (schedule.consecutiveFailures > 0)
                        Text(
                          '${schedule.consecutiveFailures} failed attempt'
                          '${schedule.consecutiveFailures == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9B1C12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (executions.isEmpty)
                    const AppCard(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No automatic purchases yet. The first one will show '
                        'here.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: kTextMuted,
                          height: 1.45,
                        ),
                      ),
                    )
                  else
                    ...executions.map(_executionTile),
                  const SizedBox(height: 16),
                  AppButton(
                    onPressed: () => _toggle(schedule),
                    child: Text(
                      schedule.isActive ? 'Pause Auto-Buy' : 'Resume Auto-Buy',
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    variant: ButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pushNamed(
                      AppRoutes.autoBuySetup,
                      arguments: schedule,
                    ),
                    child: const Text('Edit Schedule'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: kTextMuted,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: kTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _executionTile(AutoBuyExecution execution) {
    final statusLabel = switch (execution.status) {
      'Successful' => 'Successful',
      'Failed' => 'Failed',
      'Skipped' => 'Skipped',
      _ => 'Pending',
    };

    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: execution.status == 'Successful'
                  ? const Color(0xFFE6F4EC)
                  : const Color(0xFFFDE4E1),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                execution.status == 'Successful'
                    ? Icons.check
                    : Icons.priority_high,
                size: 18,
                color: execution.status == 'Successful'
                    ? kAccent
                    : const Color(0xFF9B1C12),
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
                    Expanded(
                      child: Text(
                        execution.slotLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: kTextPrimary,
                        ),
                      ),
                    ),
                    PillBadge(status: statusLabel),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  execution.status == 'Successful'
                      ? '${formatNaira(execution.amount)} charged'
                      : (execution.error ?? 'No purchase was made'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: kTextMuted,
                    height: 1.4,
                  ),
                ),
                if (execution.attempt > 1) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Attempt ${execution.attempt}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: kTextMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggle(AutoBuySchedule schedule) async {
    final pause = schedule.isActive;
    if (!pause) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Resume Auto-Buy?'),
          content: const Text(
            'Resuming authorises future automatic purchases from your wallet '
            'on this schedule.',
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
      final result = await _api.updateAutoBuySchedule(schedule.id, {
        'status': pause ? 'Paused' : 'Active',
        if (!pause) 'consent': true,
      });
      final updated = result['schedule'];
      if (updated is! Map) throw const AppFailure.invalidResponse();
      if (!mounted) return;
      setState(() {
        _schedule = AutoBuySchedule.fromJson(
          Map<String, dynamic>.from(updated),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(pause ? 'Auto-Buy paused.' : 'Auto-Buy resumed.')),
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
}
