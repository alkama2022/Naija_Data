// Tests for the processing and success screens.
//
// Processing uses a continuous spinner, so this file drives it with explicit
// pumps instead of pumpAndSettle.

import 'dart:async';

import 'package:data_naija_app/data/models/transaction.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/screens/review_purchase_screen.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers.dart';
import '../test_app.dart';

void main() {
  setUp(() {
    resetAppState();
    ConnectivityService.resetForTesting(
      instance: ConnectivityService(probe: () async => true),
    );
    ApiService.resetForTesting();
    ApiService.setInstanceForTesting(
      ApiService.withClient(
        MockClient((request) async => http.Response(
              '{"success":true,"pending":false,"newBalance":4700,"transaction":{"id":"test-tx","title":"Data Purchase","subtitle":"MTN 1GB - 30 Days","amount":-300,"status":"Successful","phone":"08012345678","ref":"DN-TEST","typeKey":"d"}}',
              200,
            )),
        connectivity: ConnectivityService(probe: () async => true),
      ),
    );
  });

  /// Opens [route] using a real navigator so pushReplacementNamed works.
  ///
  /// [settleAfter] must be false for screens that animate or run a timer
  /// (like Processing), otherwise waiting for everything would run the
  /// timer to completion before the test can look at the screen.
  Future<void> startAt(
    WidgetTester tester,
    String route, {
    bool settleAfter = true,
    Object? arguments,
  }) async {
    const key = ValueKey('start');
    await tester.pumpWidget(testApp(home: const SizedBox(key: key)));
    await settle(tester);
    final context = tester.element(find.byKey(key));
    Navigator.of(context).pushNamed(route, arguments: arguments);
    if (settleAfter) {
      await settle(tester);
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  group('processing', () {
    testWidgets('shows the spinner while the purchase is running',
        (tester) async {
      appStore.setPhone('08012345678');
      appStore.setPurchaseIdempotencyKey('spinner-test');
      final response = Completer<http.Response>();
      ApiService.setInstanceForTesting(
        ApiService.withClient(
          MockClient((_) => response.future),
          connectivity: ConnectivityService(probe: () async => true),
        ),
      );
      await startAt(
        tester,
        AppRoutes.processing,
        settleAfter: false,
        arguments: {
          'idempotencyKey': 'spinner-test',
          'quoteId': 'quote-spinner',
        },
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Processing...'), findsOneWidget);

      response.complete(http.Response(
        '{"success":true,"pending":false,"newBalance":4700,"transaction":{"id":"test-tx","title":"Data Purchase","subtitle":"MTN 1GB - 30 Days","amount":-300,"status":"Successful","phone":"08012345678","ref":"DN-TEST","typeKey":"d"}}',
        200,
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
    });

    testWidgets('a successful purchase records a transaction and shows it',
        (tester) async {
      appStore.setPhone('08012345678');
      appStore.setPurchaseIdempotencyKey('successful-test');
      final balanceBefore = appRepository.balance;

      await startAt(
        tester,
        AppRoutes.processing,
        settleAfter: false,
        arguments: {
          'idempotencyKey': 'successful-test',
          'quoteId': 'quote-successful',
        },
      );
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);

      expect(find.text('Purchase Successful'), findsOneWidget);
      expect(appRepository.balance, lessThan(balanceBefore));
      expect(appRepository.lastTransaction?.title, 'Data Purchase');
      expect(appStore.purchaseIdempotencyKey, isNull);
    });

    testWidgets('a 200 failed transaction never shows the success receipt',
        (tester) async {
      appStore.setPhone('08012345678');
      appStore.setPurchaseIdempotencyKey('failed-status-test');
      ApiService.setInstanceForTesting(
        ApiService.withClient(
          MockClient((_) async => http.Response(
                '{"success":false,"pending":false,"newBalance":5000,"transaction":{"id":"failed-tx","title":"Data Purchase","subtitle":"MTN 1GB - 30 Days","amount":-300,"status":"Failed","phone":"08012345678","ref":"DN-FAILED","typeKey":"d"}}',
                200,
              )),
          connectivity: ConnectivityService(probe: () async => true),
        ),
      );

      await startAt(
        tester,
        AppRoutes.processing,
        settleAfter: false,
        arguments: {
          'idempotencyKey': 'failed-status-test',
          'quoteId': 'quote-failed',
        },
      );
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);

      expect(find.text('Purchase Successful'), findsNothing);
      expect(find.text('Transaction Details'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
    });

    testWidgets('an unaffordable purchase goes back to the review screen',
        (tester) async {
      appStore.setPhone('08012345678');
      appStore.setPurchaseIdempotencyKey('failed-test');
      appRepository.setBalance(0);
      ApiService.setInstanceForTesting(
        ApiService.withClient(
          MockClient((request) async => http.Response(
                '{"error":"Not enough balance. Fund your wallet."}',
                400,
              )),
          connectivity: ConnectivityService(probe: () async => true),
        ),
      );

      await startAt(
        tester,
        AppRoutes.processing,
        settleAfter: false,
        arguments: {
          'idempotencyKey': 'failed-test',
          'quoteId': 'quote-unaffordable',
        },
      );
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);

      // It must not have recorded a purchase.
      expect(appRepository.lastTransaction, isNull);
      expect(find.byType(ReviewPurchaseScreen), findsOneWidget);
    });
  });

  group('success', () {
    testWidgets('shows the receipt and the two follow-up actions',
        (tester) async {
      await startAt(
        tester,
        AppRoutes.success,
        arguments: const TransactionModel(
          id: 1,
          title: 'Data Purchase',
          subtitle: 'MTN 1GB - 30 Days',
          date: '2025-04-25T14:15:00.000Z',
          amount: -300,
          status: 'Successful',
          phone: '08012345678',
          ref: 'DN-TEST',
          typeKey: 'd',
        ),
      );

      expect(find.text('Purchase Successful'), findsOneWidget);
      expect(find.text('Phone Number'), findsOneWidget);
      expect(find.text('Data Bundle'), findsOneWidget);
      expect(find.text('Reference ID'), findsOneWidget);
      expect(find.text('View Transaction'), findsOneWidget);
      expect(find.text('Back to Home'), findsOneWidget);
    });
  });
}
