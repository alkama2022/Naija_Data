// Unit tests for the password-reset API contract.
//
// These exercise ApiService against a stub HTTP client so the request path,
// method and body are verified without needing a real backend (the
// showDialog layout cannot be exercised reliably in this widget-test
// harness).

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Captures every outgoing request and returns [onRequest]'s response.
class _CapturingClient extends http.BaseClient {
  _CapturingClient(this.onRequest);

  final Future<http.StreamedResponse> Function(http.BaseRequest) onRequest;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      onRequest(request);
}

Future<http.StreamedResponse> _ok(String body) async =>
    http.StreamedResponse(
      Stream<Uint8List>.value(utf8.encode(body)),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );

ApiService _api({
  required Future<http.StreamedResponse> Function(http.BaseRequest) onRequest,
}) =>
    ApiService.withClient(
      _CapturingClient(onRequest),
      connectivity: ConnectivityService(probe: () async => true),
    );

void main() {
  group('password reset API contract', () {
    test(
        'requestPasswordReset posts the phone to /auth/password/forgot',
        () async {
      http.BaseRequest? captured;
      final api = _api(onRequest: (request) async {
        captured = request;
        return _ok('{}');
      });

      await api.requestPasswordReset('08012345678');

      expect(captured!.url.path, '/api/auth/password/forgot');
      expect(captured!.method, 'POST');
      expect(
        (captured as http.Request).body,
        jsonEncode({'phone': '08012345678'}),
      );
    });

    test(
        'resetPassword posts phone, otp and newPassword to /auth/password/reset',
        () async {
      http.BaseRequest? captured;
      final api = _api(onRequest: (request) async {
        captured = request;
        return _ok('{}');
      });

      await api.resetPassword(
        phone: '08012345678',
        otp: '123456',
        newPassword: 'newPass123',
      );

      expect(captured!.url.path, '/api/auth/password/reset');
      expect(captured!.method, 'POST');
      expect(
        (captured as http.Request).body,
        jsonEncode({
          'phone': '08012345678',
          'otp': '123456',
          'newPassword': 'newPass123',
        }),
      );
    });
  });
}
