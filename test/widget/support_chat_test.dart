import 'dart:convert';

import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/screens/support_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _SupportHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final isConversationsRequest = request.method == 'GET' &&
        request.url.path.endsWith('/support/conversations');
    return http.StreamedResponse(
      Stream<List<int>>.value(
        utf8.encode(
          jsonEncode({
            if (isConversationsRequest) 'conversations': <dynamic>[],
            if (!isConversationsRequest) 'error': 'Not found',
          }),
        ),
      ),
      isConversationsRequest ? 200 : 404,
      headers: const {'content-type': 'application/json'},
    );
  }
}

class _AvailableConnectivity extends ConnectivityService {
  @override
  Future<bool> hasConnection({bool force = false}) async => true;
}

void main() {
  testWidgets('shows a helpful empty state and validates new requests',
      (tester) async {
    final api = ApiService.withClient(
      _SupportHttpClient(),
      connectivity: _AvailableConnectivity(),
    );
    addTearDown(api.dispose);

    await tester.pumpWidget(
      MaterialApp(home: SupportChatScreen(apiService: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('We’re here to help'), findsOneWidget);
    await tester.tap(find.text('Start a conversation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to support'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter at least 5 characters.'), findsOneWidget);
  });
}
