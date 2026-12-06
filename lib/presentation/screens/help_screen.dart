import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/whatsapp_contact_option.dart';
import 'package:flutter/material.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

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
                  'Help & Support',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: kTextPrimary,
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 18, 0, 30),
                children: [
                  AppCard(
                    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    padding: const EdgeInsets.all(16),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pushNamed(AppRoutes.supportChat),
                      child: const Row(
                        children: [
                          Icon(Icons.support_agent, color: kAccent, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('In-app Support', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                SizedBox(height: 3),
                                Text('Start or continue a persistent support conversation.', style: TextStyle(color: kTextMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: kTextMuted),
                        ],
                      ),
                    ),
                  ),
                  const WhatsAppSupportOption(),
                  const WhatsAppChannelOption(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
