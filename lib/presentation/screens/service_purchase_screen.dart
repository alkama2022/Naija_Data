import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/data/models/service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_button.dart';
import 'package:flutter/material.dart';

class ServicePurchaseScreen extends StatelessWidget {
  const ServicePurchaseScreen({super.key, required this.kind});

  final ServiceKind kind;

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
                Expanded(
                  child: Text(
                    kind.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: kTextMuted,
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: kPagePadding),
              child: Text(
                'This service is unavailable because the backend does not '
                'currently provide a live purchase endpoint. No payment has '
                'been taken.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: kTextMuted,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kPagePadding),
              child: AppButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.buyData),
                child: const Text('Buy Data'),
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
