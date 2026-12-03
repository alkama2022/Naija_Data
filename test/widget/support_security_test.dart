// Tests for the security and help/support screens.

import 'package:data_naija_app/presentation/screens/help_screen.dart';
import 'package:data_naija_app/presentation/screens/security_screen.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import '../test_app.dart';

void main() {
  setUp(resetAppState);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(testApp(home: screen));
    await settle(tester);
  }

  group('security', () {
    testWidgets('shows the fingerprint and balance switches', (tester) async {
      await pump(tester, const SecurityScreen());

      expect(find.text('Security'), findsOneWidget);
      expect(find.text('Fingerprint'), findsOneWidget);
      expect(find.text('Show wallet balance'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(2));
    });

    testWidgets('fingerprint remains disabled without biometric support',
        (tester) async {
      await pump(tester, const SecurityScreen());

      final fingerprintSwitch = tester.widget<Switch>(
        find.byType(Switch).first,
      );
      expect(fingerprintSwitch.onChanged, isNull);
      expect(appStore.fingerprintEnabled, isFalse);
    });

    testWidgets('the balance switch toggles the home balance visibility',
        (tester) async {
      await pump(tester, const SecurityScreen());

      // The switch is on while the balance is visible.
      expect(appStore.balanceHidden, isFalse);

      await tester.tap(find.byType(Switch).last);
      await settle(tester);

      expect(appStore.balanceHidden, isTrue);
    });
  });

  group('help', () {
    testWidgets('does not show unverified FAQ or support content',
        (tester) async {
      await pump(tester, const HelpScreen());

      expect(find.text('Help & Support'), findsOneWidget);
      expect(
        find.textContaining('verified support contact details'),
        findsOneWidget,
      );
      expect(find.text('Chat with Support'), findsNothing);
    });
  });
}
