// Unit tests for the backend API service.

import 'dart:convert';
import 'dart:typed_data';

import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers.dart';

class _StubHttpClient extends http.BaseClient {
  _StubHttpClient(this.handler);

  final Future<http.StreamedResponse> Function(Uri) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      handler(request.url);
}

class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity(this.online);

  final bool online;

  @override
  Future<bool> hasConnection({bool force = false}) async => online;
}

http.StreamedResponse _json(Object body, int status) => http.StreamedResponse(
      Stream<Uint8List>.value(
        Uint8List.fromList(utf8.encode(jsonEncode(body))),
      ),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );

void main() {
  setUp(() async {
    resetAppState();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ApiService.getTransactions', () {
    test('returns the backend list from a bare JSON array', () async {
      Uri? seenUri;
      final api = ApiService.withClient(
        _StubHttpClient((uri) async {
          seenUri = uri;
          return _json(
            <Map<String, dynamic>>[
              {
                'id': 'tx-1',
                'title': 'Data Purchase',
                'subtitle': 'MTN 1GB',
                'amount': -1000,
                'status': 'Successful',
                'phone': '08012345678',
                'ref': 'DN123456789',
                'typeKey': 'd',
                'createdAt': '2025-04-25T14:15:00.000Z',
              },
            ],
            200,
          );
        }),
        connectivity: _FakeConnectivity(true),
      );

      final transactions = await api.getTransactions();

      expect(transactions.length, 1);
      expect(transactions.first['ref'], 'DN123456789');
      expect(seenUri!.path, contains('/wallet/transactions'));
    });

    test('sends the status and query filters', () async {
      Uri? seenUri;
      final api = ApiService.withClient(
        _StubHttpClient((uri) async {
          seenUri = uri;
          return _json(<Map<String, dynamic>>[], 200);
        }),
        connectivity: _FakeConnectivity(true),
      );

      await api.getTransactions(status: 'Failed', query: 'airtime');

      expect(seenUri!.path, contains('/wallet/transactions'));
      expect(seenUri!.queryParameters['status'], 'Failed');
      expect(seenUri!.queryParameters['q'], 'airtime');
    });

    test('rejects a successful response with a non-list body', () async {
      final api = ApiService.withClient(
        _StubHttpClient((uri) async => _json({'unexpected': true}, 200)),
        connectivity: _FakeConnectivity(true),
      );

      await expectLater(
        api.getTransactions(),
        throwsA(isA<AppFailure>()),
      );
    });
  });

  group('mobile API responses', () {
    test('bootstrap loads one compact mobile payload', () async {
      final api = ApiService.withClient(
        MockClient((request) async {
          expect(request.url.path, endsWith('/mobile/bootstrap'));
          expect(request.headers['X-Client-Type'], 'flutter-mobile');
          expect(request.headers['X-App-Version'], '1.0.0+1');
          return http.Response(
            jsonEncode({
              'profile': {'id': 'u1', 'pinSet': false},
              'wallet': {'balance': 5000, 'balanceHidden': false},
              'networks': <Map<String, dynamic>>[],
              'plans': <Map<String, dynamic>>[],
              'recentTransactions': <Map<String, dynamic>>[],
              'paymentMethods': <Map<String, dynamic>>[],
            }),
            200,
          );
        }),
        connectivity: _FakeConnectivity(true),
      );

      final data = await api.getMobileBootstrap();

      expect(data['profile']['id'], 'u1');
      expect(data['wallet']['balance'], 5000);
    });

    test('health returns the database status payload', () async {
      final api = ApiService.withClient(
        MockClient((_) async => http.Response(
              jsonEncode({
                'status': 'ok',
                'database': 'ok',
                'timestamp': '2026-12-06T18:00:00.000Z',
              }),
              200,
            )),
        connectivity: _FakeConnectivity(true),
      );

      final data = await api.getMobileHealth();

      expect(data['status'], 'ok');
      expect(data['database'], 'ok');
    });
  });

  group('catalogue API responses', () {
    test('getNetworks reads the backend bare array', () async {
      final api = ApiService.withClient(
        _StubHttpClient((uri) async => _json(
              <Map<String, dynamic>>[
                {
                  'id': 'MTN',
                  'name': 'MTN',
                  'abbreviation': 'MTN',
                  'bgColor': '#FFCC00',
                  'fgColor': '#10231A',
                },
              ],
              200,
            )),
        connectivity: _FakeConnectivity(true),
      );

      final networks = await api.getNetworks();

      expect(networks, hasLength(1));
      expect(networks.first['name'], 'MTN');
    });

    test('getDataPlans reads bare arrays and can request all types', () async {
      Uri? seenUri;
      final api = ApiService.withClient(
        _StubHttpClient((uri) async {
          seenUri = uri;
          return _json(
            <Map<String, dynamic>>[
              {
                'id': 'MTN-SME-1GB',
                'type': 'SME',
                'gb': '1GB',
                'days': '30 Days',
                'price': 300,
                'isHot': false,
              },
            ],
            200,
          );
        }),
        connectivity: _FakeConnectivity(true),
      );

      final plans = await api.getDataPlans('MTN');

      expect(plans, hasLength(1));
      expect(plans.first['id'], 'MTN-SME-1GB');
      expect(seenUri!.queryParameters, {'network': 'MTN'});
    });
  });

  group('ApiService.purchaseDataBundle', () {
    test('sends the idempotency key and transaction PIN securely in headers',
        () async {
      final api = ApiService.withClient(
        MockClient((request) async {
          expect(request.headers['Idempotency-Key'], 'request-once');
          expect(request.headers['X-Transaction-Pin'], '1234');
          expect(request.body, contains('"phone":"08012345678"'));
          expect(request.body, contains('"quoteId":"quote-123"'));
          return http.Response(
            '{"transaction":{"status":"Successful"}}',
            200,
          );
        }),
        connectivity: _FakeConnectivity(true),
      );

      await api.purchaseDataBundle(
        network: 'MTN',
        type: '1GB - 30 Days',
        phone: '08012345678',
        quoteId: 'quote-123',
        idempotencyKey: 'request-once',
        transactionPin: '1234',
      );
    });

    test('accepts a pending 202 response', () async {
      final api = ApiService.withClient(
        _StubHttpClient((uri) async => _json(
              <String, dynamic>{
                'success': false,
                'pending': true,
                'transaction': <String, dynamic>{
                  'id': 'tx-pending',
                  'title': 'Data Purchase',
                  'subtitle': 'MTN 1GB - 30 Days',
                  'amount': -300,
                  'status': 'Processing',
                  'phone': '08012345678',
                  'ref': 'DN-PENDING',
                },
                'newBalance': 4700,
              },
              202,
            )),
        connectivity: _FakeConnectivity(true),
      );

      final result = await api.purchaseDataBundle(
        network: 'MTN',
        type: '1GB - 30 Days',
        dataType: 'SME',
        phone: '08012345678',
        quoteId: 'quote-123',
        planId: 'plan-1',
        idempotencyKey: 'pending-order',
      );

      expect(result['pending'], true);
      expect(result['transaction']['status'], 'Processing');
    });

    test('requests a customer-bound price quote for the selected plan',
        () async {
      final api = ApiService.withClient(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, endsWith('/purchase/quote'));
          expect(request.body, '{"planId":"plan-1"}');
          return http.Response(
            jsonEncode({
              'quoteId': 'quote-1',
              'plan': {'id': 'plan-1'},
              'sellingPrice': 350,
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 2))
                  .toUtc()
                  .toIso8601String(),
            }),
            201,
          );
        }),
        connectivity: _FakeConnectivity(true),
      );

      final quote = await api.requestPurchaseQuote(planId: 'plan-1');

      expect(quote.quoteId, 'quote-1');
      expect(quote.planId, 'plan-1');
      expect(quote.sellingPrice, 350);
    });

    test('exposes a replacement quote when supplier repricing needs consent',
        () async {
      final api = ApiService.withClient(
        MockClient((_) async => http.Response(
              jsonEncode({
                'error': 'The selling price changed.',
                'currentQuote': {
                  'quoteId': 'quote-repriced',
                  'sellingPrice': 375,
                  'expiresAt': DateTime.now()
                      .add(const Duration(minutes: 2))
                      .toUtc()
                      .toIso8601String(),
                },
              }),
              409,
            )),
        connectivity: _FakeConnectivity(true),
      );

      await expectLater(
        api.purchaseDataBundle(
          network: 'MTN',
          type: '1GB - 30 Days',
          phone: '08012345678',
          quoteId: 'quote-old',
        ),
        throwsA(
          isA<PurchasePriceChangedFailure>().having(
            (failure) => failure.quote.sellingPrice,
            'replacement selling price',
            375,
          ),
        ),
      );
    });
  });
}
