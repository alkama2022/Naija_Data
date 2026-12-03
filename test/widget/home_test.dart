// Tests for the home screen: content, the header actions, the quick
// actions, the support shortcut, and the layout at phone sizes.

import 'dart:convert';
import 'dart:typed_data';

import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/presentation/screens/home_screen.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/transaction_item.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers.dart';
import '../test_app.dart';

void main() {
  setUp(() {
    resetAppState();
    ApiService.setInstanceForTesting(testApi);
  });

  /// Pumps the home screen on a phone-sized viewport.
  ///
  /// The viewport is the prototype's 390 × 844 so the layout matches the
  /// design and overflows are caught rather than hidden by a tall screen.
  Future<void> pumpHome(WidgetTester tester,
      {Size size = const Size(390, 844), ApiService? apiService}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      testApp(home: HomeScreen(apiService: apiService ?? testApi)),
    );
    await settle(tester);
  }

  group('home content', () {
    testWidgets('shows the greeting, wallet and section headings',
        (tester) async {
      await pumpHome(tester);

      expect(find.text('Hello, Amina'), findsOneWidget);
      expect(find.textContaining('Good '), findsOneWidget);
      expect(find.text('₦5,000.00'), findsOneWidget);
      expect(find.text('Wallet Balance'), findsOneWidget);
      expect(find.text('Fund Wallet'), findsOneWidget);
      expect(find.text('Referral · ₦350'), findsOneWidget);
      expect(find.text('Bank transfer accounts unavailable'), findsOneWidget);
      expect(find.text('6684717385'), findsNothing);
      expect(find.text('0123456789'), findsNothing);
      expect(find.text('500MB'), findsWidgets);
      expect(find.text('Popular Data Bundles'), findsOneWidget);
      expect(find.text('Recent Transactions'), findsOneWidget);
      expect(find.text('Auto-Buy'), findsOneWidget);
      expect(find.text('Verify Account'), findsOneWidget);
      expect(find.text('NIN or BVN'), findsOneWidget);
    });

    testWidgets('uses authenticated KYC status, not cached local state',
        (tester) async {
      await pumpHome(tester);

      expect(
        find.text('Verify your identity to complete KYC ›'),
        findsOneWidget,
      );

      appStore.setKycVerified(true);
      await settle(tester);

      expect(
        find.text('Verify your identity to complete KYC ›'),
        findsOneWidget,
      );
    });

    testWidgets('lists the recent transactions', (tester) async {
      await pumpHome(tester);

      expect(find.byType(TransactionItem), findsNWidgets(2));
    });

    testWidgets('shows Auto-Buy count from authenticated schedules',
        (tester) async {
      await pumpHome(
        tester,
        apiService: _homeApi(
          schedules: [
            {'status': 'Active'},
            {'status': 'Paused'},
            {'status': 'Active'},
          ],
        ),
      );

      expect(find.text('2 active schedules'), findsOneWidget);
    });

    testWidgets('shows another customer only from that customer API response',
        (tester) async {
      final api = _homeApi(
        profile: {
          'id': 'customer-2',
          'fullName': 'Tunde Balogun',
          'kycVerified': true,
        },
        transactions: [
          {
            'id': 'private-tx',
            'title': 'Customer-specific transaction',
            'subtitle': 'Airtel 2GB',
            'amount': -700,
            'status': 'Successful',
            'phone': '08000000002',
            'ref': 'PRIVATE-REF',
            'typeKey': 'd',
          },
        ],
      );
      await pumpHome(tester, apiService: api);

      expect(find.text('Hello, Tunde'), findsOneWidget);
      expect(find.text('Customer-specific transaction'), findsOneWidget);
      expect(find.text('Hello, Amina'), findsNothing);
      expect(find.text('Data Purchase'), findsNothing);
      expect(find.text('Verified'), findsOneWidget);
      expect(
        find.text('Verify your identity to complete KYC ›'),
        findsNothing,
      );
    });

    testWidgets('shows explicit empty and error states without mock fallbacks',
        (tester) async {
      final api = _homeApi(
        failProfile: true,
        transactions: const [],
        plans: const [],
      );
      await pumpHome(tester, apiService: api);

      expect(find.text('Hello, there'), findsOneWidget);
      expect(find.text('Profile unavailable'), findsWidgets);
      expect(find.text('No transactions yet.'), findsOneWidget);
      expect(
        find.text('No data bundles are available right now.'),
        findsOneWidget,
      );
      expect(find.text('Bank transfer accounts unavailable'), findsOneWidget);
      expect(find.text('Hello, Chinedu'), findsNothing);
      expect(find.text('6684717385'), findsNothing);
    });
  });

  group('home actions', () {
    testWidgets('the notifications button opens the notifications screen',
        (tester) async {
      await pumpHome(tester);

      await tester.tap(find.byIcon(Icons.notifications_none));
      await settle(tester);

      expect(find.text('Notifications'), findsWidgets);
    });

    testWidgets('the profile avatar opens the profile screen', (tester) async {
      await pumpHome(tester);

      await tester.tap(find.text('AO'));
      await settle(tester);

      expect(find.text('DataNaija Customer'), findsWidgets);
    });

    testWidgets('the Buy Data quick action opens the buy screen',
        (tester) async {
      await pumpHome(tester);

      await tester.tap(find.text('Buy Data'));
      await settle(tester);

      expect(find.text('Select Network'), findsOneWidget);
    });

    testWidgets('the Transactions quick action opens the history',
        (tester) async {
      await pumpHome(tester);

      // Two "Transactions" labels exist only in the nav, so tap the quick
      // action by its first occurrence.
      await tester.tap(find.text('Transactions').first);
      await settle(tester);

      expect(find.text('All'), findsWidgets);
    });

    testWidgets('the Auto-Buy card opens the Auto-Buy list', (tester) async {
      await pumpHome(tester);

      await tester.ensureVisible(find.text('Auto-Buy'));
      await settle(tester);
      await tester.tap(find.text('Auto-Buy'));
      await settle(tester);

      expect(find.text('Auto-Buy'), findsWidgets);
      // The empty state is the copy shown when there are no rules.
      expect(find.textContaining('No Auto-Buy'), findsWidgets);
    });

    testWidgets('the Verify Account card opens the KYC screen', (tester) async {
      await pumpHome(tester);

      await tester.ensureVisible(find.text('Verify Account'));
      await settle(tester);
      await tester.tap(find.text('Verify Account'));
      await settle(tester);

      expect(find.text('Verify your identity'), findsOneWidget);
      expect(find.text('BVN'), findsOneWidget);
      expect(find.text('NIN'), findsOneWidget);
    });

    testWidgets('the Verify Account card reflects the verified state',
        (tester) async {
      await pumpHome(
        tester,
        apiService: _homeApi(
          profile: {
            'id': 'verified-customer',
            'fullName': 'Verified Customer',
            'kycVerified': true,
          },
        ),
      );

      expect(find.text('Verify Account'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
    });

    testWidgets('the bottom nav opens the profile screen', (tester) async {
      await pumpHome(tester);

      await tester.tap(find.text('Profile'));
      await settle(tester);

      expect(find.text('DataNaija Customer'), findsWidgets);
    });

    testWidgets('the support shortcut is shown on home', (tester) async {
      await pumpHome(tester);

      expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    });

    testWidgets('the Referral button opens the referral screen',
        (tester) async {
      await pumpHome(tester);

      await tester.tap(find.textContaining('Referral'));
      await settle(tester);

      expect(find.text('Referral bonus'), findsOneWidget);
    });
  });

  group('home layout', () {
    for (final size in const [
      Size(390, 844),
      Size(360, 640),
      Size(320, 568),
      Size(412, 915),
    ]) {
      testWidgets('lays out without overflow at $size', (tester) async {
        await pumpHome(tester, size: size);

        expect(tester.takeException(), isNull);
      });
    }
  });
}

ApiService _homeApi({
  Map<String, dynamic> profile = const {
    'id': 'customer-1',
    'fullName': 'Amina Okafor',
    'kycVerified': false,
  },
  List<Map<String, dynamic>> transactions = const [
    {
      'id': 'tx-1',
      'title': 'Customer data purchase',
      'subtitle': 'MTN 1GB',
      'amount': -300,
      'status': 'Successful',
      'phone': '08000000001',
      'ref': 'CUSTOMER-REF-1',
      'typeKey': 'd',
    },
  ],
  List<Map<String, dynamic>> plans = const [
    {
      'id': 'plan-1',
      'type': 'SME',
      'gb': '1GB',
      'days': '30 Days',
      'price': 300,
    },
  ],
  List<Map<String, dynamic>> schedules = const [],
  bool failProfile = false,
}) {
  final client = _HomeHttpClient((uri) async {
    if (uri.path.endsWith('/auth/me')) {
      final body = failProfile
          ? <String, dynamic>{'error': 'Profile unavailable'}
          : <String, dynamic>{'user': profile};
      return _jsonResponse(body, statusCode: failProfile ? 503 : 200);
    }
    if (uri.path.endsWith('/wallet/balance')) {
      return _jsonResponse({'balance': 8765});
    }
    if (uri.path.endsWith('/wallet/transactions')) {
      return _jsonResponse(transactions);
    }
    if (uri.path.endsWith('/networks')) {
      return _jsonResponse([
        {
          'id': 'MTN',
          'name': 'MTN',
          'abbreviation': 'MTN',
          'bgColor': '#FFCC00',
          'fgColor': '#10231A',
        },
      ]);
    }
    if (uri.path.endsWith('/data-plans')) return _jsonResponse(plans);
    if (uri.path.endsWith('/auto-buy')) return _jsonResponse(schedules);
    if (uri.path.endsWith('/referral/me')) {
      return _jsonResponse({'referralBonus': 350});
    }
    return _jsonResponse({'error': 'Not found'}, statusCode: 404);
  });
  return ApiService.withClient(
    client,
    connectivity: ConnectivityService(probe: () async => true),
  );
}

http.StreamedResponse _jsonResponse(Object body, {int statusCode = 200}) {
  return http.StreamedResponse(
    Stream<Uint8List>.value(Uint8List.fromList(utf8.encode(jsonEncode(body)))),
    statusCode,
    headers: const {'content-type': 'application/json'},
  );
}

class _HomeHttpClient extends http.BaseClient {
  _HomeHttpClient(this.handler);

  final Future<http.StreamedResponse> Function(Uri) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return handler(request.url);
  }
}
