// Unsupported purchase services stay disabled and never change wallet state.

import 'package:data_naija_app/data/models/service.dart';
import 'package:data_naija_app/presentation/screens/home_screen.dart';
import 'package:data_naija_app/presentation/screens/service_purchase_screen.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import '../test_app.dart';

void main() {
  setUp(resetAppState);

  Future<void> pumpService(WidgetTester tester, ServiceKind kind) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      testApp(home: ServicePurchaseScreen(kind: kind)),
    );
    await settle(tester);
  }

  group('services on home', () {
    testWidgets('the services grid opens every service', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(testApp(home: const HomeScreen()));
      await settle(tester);

      // Each tile opens the shared screen with the matching title.
      for (final kind in ServiceKind.values) {
        final tile = find.text(kind.tileLabel);
        await tester.ensureVisible(tile);
        await settle(tester);
        await tester.tap(tile);
        await settle(tester);

        expect(find.text(kind.title), findsWidgets);
        expect(find.textContaining('backend does not'), findsOneWidget);

        await tester.pageBack();
        await settle(tester);
      }
    });
  });

  testWidgets('unsupported services show unavailable and never debit wallet',
      (tester) async {
    final initialBalance = appRepository.balance;
    for (final kind in ServiceKind.values) {
      await pumpService(tester, kind);
      expect(find.textContaining('backend does not'), findsOneWidget);
      expect(find.text('Purchase Successful'), findsNothing);
      expect(appRepository.balance, initialBalance);
    }
  });
}
