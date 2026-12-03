import 'package:data_naija_app/core/utils/auto_buy_frequency.dart';
import 'package:data_naija_app/core/utils/storage_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/screens/auto_buy_detail_screen.dart';
import 'package:data_naija_app/presentation/screens/auto_buy_list_screen.dart';
import 'package:data_naija_app/presentation/screens/auto_buy_setup_screen.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers.dart';
import '../test_app.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    ApiService.setInstanceForTesting(testApi);
    await autoBuyRepository.clearCustomerData();
    resetAppState();
  });

  testWidgets('setup uses the backend catalogue for available bundles',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    appStore.setPhone('08012345678');

    await tester.pumpWidget(testApp(home: const AutoBuySetupScreen()));
    await tester.pumpAndSettle();

    expect(find.text('New Auto-Buy'), findsOneWidget);
    expect(find.text('Select Network'), findsOneWidget);
    expect(find.text('1GB'), findsWidgets);
    expect(find.text('Activate Auto-Buy'), findsOneWidget);

    final activate = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Activate Auto-Buy'),
    );
    expect(activate.onPressed, isNull);

    await tester.tap(find.text('1GB').first, warnIfMissed: false);
    await tester.pumpAndSettle();
    final selectedActivate = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Activate Auto-Buy'),
    );
    expect(selectedActivate.onPressed, isNotNull);
  });

  testWidgets('list ignores schedules stored in the local demo repository',
      (tester) async {
    await autoBuyRepository.create(
      network: 'MTN',
      planType: 'SME',
      planGb: '1GB',
      planDays: '30 Days',
      price: 300,
      phone: '08012345678',
      frequency: 'daily',
      interval: 1,
      unit: AutoBuyUnit.days,
      daysOfWeek: const [],
      timeOfDay: '08:00',
    );

    await tester.pumpWidget(testApp(home: const AutoBuyListScreen()));
    await tester.pumpAndSettle();

    expect(find.text('No Auto-Buy schedules yet'), findsOneWidget);
    expect(find.text('1GB · 30 Days'), findsNothing);
  });

  testWidgets('missing schedule returns an explicit backend error state',
      (tester) async {
    await tester.pumpWidget(
      testApp(home: const AutoBuyDetailScreen(scheduleId: 'missing')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Failed to load Auto-Buy schedule'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
