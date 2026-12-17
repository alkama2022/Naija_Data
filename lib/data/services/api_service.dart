import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:data_naija_app/core/config/app_config.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/auth_service.dart';
import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/data/models/purchase_quote.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService._internal({http.Client? client, ConnectivityService? connectivity})
      : _client = client ?? http.Client(),
        _connectivity = connectivity ?? ConnectivityService.instance;

  static ApiService _instance = ApiService._internal();

  factory ApiService() => _instance;

  /// Builds an isolated service for tests. It does not replace the app-wide
  /// singleton unless [setInstanceForTesting] is called.
  @visibleForTesting
  factory ApiService.withClient(
    http.Client client, {
    ConnectivityService? connectivity,
  }) =>
      ApiService._internal(client: client, connectivity: connectivity);

  @visibleForTesting
  static void setInstanceForTesting(ApiService service) {
    _instance = service;
  }

  @visibleForTesting
  static void resetForTesting() {
    _instance = ApiService._internal();
  }

  final http.Client _client;
  final ConnectivityService _connectivity;

  /// A slow request must never leave the customer staring at a spinner.
  static const Duration requestTimeout = Duration(seconds: 20);

  Future<Map<String, String>> _getHeaders({bool includeAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-Client-Type': 'flutter-mobile',
      'X-App-Version': '1.0.0+1',
    };
    if (includeAuth && AuthService.token != null) {
      headers.addAll(AuthService.authHeaders);
    }
    return headers;
  }

  /// Runs a request with a connectivity pre-check, a timeout, and a single
  /// place that translates transport errors into [AppFailure]s.
  Future<http.Response> _send(Future<http.Response> Function() request) async {
    if (!await _connectivity.hasConnection()) {
      throw const AppFailure.offline();
    }

    try {
      return await request().timeout(requestTimeout);
    } on AppFailure {
      rethrow;
    } on TimeoutException {
      throw const AppFailure.timeout();
    } on SocketException {
      _connectivity.markOffline();
      throw const AppFailure.backend();
    } on HandshakeException {
      throw const AppFailure.backend();
    } on http.ClientException {
      throw const AppFailure.backend();
    } on FormatException {
      throw const AppFailure.invalidResponse();
    }
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    if (response.body.trim().isEmpty) return const <String, dynamic>{};

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return <String, dynamic>{'data': decoded};
    } on FormatException {
      throw const AppFailure.invalidResponse();
    }
  }

  AppFailure _failureFromResponse(
    http.Response response,
    Map<String, dynamic> data, {
    required String fallback,
    bool authenticated = false,
  }) {
    final serverMessage = (data['error'] ?? data['message'])?.toString().trim();
    final hasServerMessage = serverMessage != null && serverMessage.isNotEmpty;

    if (response.statusCode == 401 || response.statusCode == 403) {
      return AppFailure(
        kind:
            authenticated ? AppFailureKind.unauthorized : AppFailureKind.server,
        message: hasServerMessage
            ? serverMessage
            : (authenticated
                ? 'Your session has expired. Please sign in again.'
                : 'Incorrect details. Please check and try again.'),
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode >= 500) {
      return AppFailure(
        kind: AppFailureKind.server,
        message: hasServerMessage
            ? serverMessage
            : 'DataNaija is temporarily unavailable. Please try again.',
        statusCode: response.statusCode,
      );
    }

    return AppFailure(
      kind: AppFailureKind.server,
      message: hasServerMessage ? serverMessage : fallback,
      statusCode: response.statusCode,
    );
  }

  Future<Map<String, dynamic>> _getObject(
    Uri uri, {
    bool includeAuth = true,
    required String failureMessage,
  }) async {
    final headers = await _getHeaders(includeAuth: includeAuth);
    final response = await _send(() => _client.get(uri, headers: headers));
    final data = _decodeMap(response);

    if (response.statusCode == 200 || response.statusCode == 202) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: failureMessage,
      authenticated: includeAuth,
    );
  }

  Future<Map<String, dynamic>> signIn(String phone, String password) async {
    final headers = await _getHeaders(includeAuth: false);
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/signin'),
        headers: headers,
        body: jsonEncode({'identifier': phone, 'password': password}),
      ),
    );

    final data = _decodeMap(response);
    if (response.statusCode == 200) {
      final token = data['token'];
      if (token is! String || token.isEmpty) {
        throw const AppFailure.invalidResponse();
      }
      await AuthService.saveToken(token);
      final user = data['user'];
      if (user is Map) {
        await AuthService.saveUser(Map<String, dynamic>.from(user));
      }
      return data;
    }

    throw _failureFromResponse(response, data, fallback: 'Sign in failed');
  }

  Future<Map<String, dynamic>> signUp(
    String fullName,
    String phone,
    String email,
    String password,
  ) async {
    final headers = await _getHeaders(includeAuth: false);
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/signup'),
        headers: headers,
        body: jsonEncode({
          'fullName': fullName,
          'phone': phone,
          if (email.isNotEmpty) 'email': email,
          'password': password,
        }),
      ),
    );

    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) {
      final token = data['token'];
      if (token is! String || token.isEmpty) {
        throw const AppFailure.invalidResponse();
      }
      await AuthService.saveToken(token);
      final user = data['user'];
      if (user is Map) {
        await AuthService.saveUser(Map<String, dynamic>.from(user));
      }
      return data;
    }

    throw _failureFromResponse(response, data, fallback: 'Sign up failed');
  }

  /// Confirms that a saved token is still accepted by the backend.
  ///
  /// Returns normally for a valid session. A 401/403 clears the saved token
  /// so the app can follow the normal signed-out flow instead of showing
  /// protected screens with an expired session.
  Future<void> verifySession() async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.get(
        Uri.parse('${AppConfig.apiUrl}/wallet/balance'),
        headers: headers,
      ),
    );
    final data = _decodeMap(response);

    if (response.statusCode == 200) return;

    final failure = _failureFromResponse(
      response,
      data,
      fallback: 'Your session could not be verified. Please try again.',
      authenticated: true,
    );
    if (failure.isUnauthorized) {
      await AuthService.clearAuth();
    }
    throw failure;
  }

  Future<Map<String, dynamic>> getCurrentUser() {
    return _getObject(
      Uri.parse('${AppConfig.apiUrl}/auth/me'),
      failureMessage: 'Failed to load your account profile',
    );
  }

  Future<Map<String, dynamic>> updateProfile({
    String? fullName,
    String? email,
    bool? fingerprintEnabled,
    bool? balanceHidden,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.patch(
        Uri.parse('${AppConfig.apiUrl}/auth/profile'),
        headers: headers,
        body: jsonEncode({
          if (fullName != null) 'fullName': fullName,
          if (email != null) 'email': email,
          if (fingerprintEnabled != null) 'fingerprintEnabled': fingerprintEnabled,
          if (balanceHidden != null) 'balanceHidden': balanceHidden,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Failed to update profile',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> requestPasswordReset(String phone) async {
    final headers = await _getHeaders(includeAuth: false);
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/password/forgot'),
        headers: headers,
        body: jsonEncode({'phone': phone}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not request a password reset',
    );
  }

  Future<Map<String, dynamic>> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  }) async {
    final headers = await _getHeaders(includeAuth: false);
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/password/reset'),
        headers: headers,
        body: jsonEncode({
          'phone': phone,
          'otp': otp,
          'newPassword': newPassword,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not reset your password',
    );
  }

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/password'),
        headers: headers,
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not change your password',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> setTransactionPin({
    required String pin,
    String? currentPin,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auth/pin'),
        headers: headers,
        body: jsonEncode({
          'pin': pin,
          if (currentPin != null) 'currentPin': currentPin,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not set transaction PIN',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> clearTransactionPin({
    required String currentPin,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.delete(
        Uri.parse('${AppConfig.apiUrl}/auth/pin'),
        headers: headers,
        body: jsonEncode({'currentPin': currentPin}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not remove transaction PIN',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> verifyKycIdentity({
    required String type,
    required String id,
    required bool consent,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/kyc/verify'),
        headers: headers,
        body: jsonEncode({
          'type': type,
          'id': id,
          'consent': consent,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Identity verification failed',
      authenticated: true,
    );
  }

  Future<void> logout() async {
    final headers = await _getHeaders();
    try {
      await _send(
        () => _client.post(
          Uri.parse('${AppConfig.apiUrl}/auth/logout'),
          headers: headers,
          body: '{}',
        ),
      );
    } finally {
      await AuthService.clearAuth();
    }
  }

  Future<Map<String, dynamic>> getWalletBalance() {
    return _getObject(
      Uri.parse('${AppConfig.apiUrl}/wallet/balance'),
      failureMessage: 'Failed to get balance',
    );
  }

  Future<Map<String, dynamic>> getReferralInformation() {
    return _getObject(
      Uri.parse('${AppConfig.apiUrl}/referral/me'),
      failureMessage: 'Failed to load referral information',
    );
  }

  Future<List<dynamic>> getAutoBuySchedules() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/auto-buy'),
      failureMessage: 'Failed to load Auto-Buy schedules',
    );
    final schedules = data['data'];
    if (schedules is! List) throw const AppFailure.invalidResponse();
    return schedules;
  }

  Future<Map<String, dynamic>> getAutoBuySchedule(String id) {
    return _getObject(
      Uri.parse('${AppConfig.apiUrl}/auto-buy/$id'),
      failureMessage: 'Failed to load Auto-Buy schedule',
    );
  }

  Future<Map<String, dynamic>> createAutoBuySchedule(
    Map<String, dynamic> schedule,
  ) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/auto-buy'),
        headers: headers,
        body: jsonEncode(schedule),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not create Auto-Buy schedule',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> updateAutoBuySchedule(
    String id,
    Map<String, dynamic> changes,
  ) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.patch(
        Uri.parse('${AppConfig.apiUrl}/auto-buy/$id'),
        headers: headers,
        body: jsonEncode(changes),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not update Auto-Buy schedule',
      authenticated: true,
    );
  }

  Future<void> deleteAutoBuySchedule(String id) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.delete(
        Uri.parse('${AppConfig.apiUrl}/auto-buy/$id'),
        headers: headers,
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not delete Auto-Buy schedule',
      authenticated: true,
    );
  }

  Future<List<dynamic>> getAutoBuyExecutions(String scheduleId) async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/auto-buy/$scheduleId/executions'),
      failureMessage: 'Failed to load Auto-Buy history',
    );
    final executions = data['data'];
    if (executions is! List) throw const AppFailure.invalidResponse();
    return executions;
  }

  Future<List<dynamic>> getNotifications({String filter = 'All'}) async {
    final uri = Uri.parse('${AppConfig.apiUrl}/notifications')
        .replace(queryParameters: {'filter': filter});
    final data = await _getObject(
      uri,
      failureMessage: 'Failed to load notifications',
    );
    final notifications = data['data'];
    if (notifications is! List) throw const AppFailure.invalidResponse();
    return notifications;
  }

  Future<Map<String, dynamic>> reconcileOrder({
    required String reference,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/purchase/reconcile'),
        headers: headers,
        body: jsonEncode({'reference': reference}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not reconcile transaction',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> purchaseDataBundle({
    required String network,
    required String type,
    String? dataType,
    required String phone,
    String? planId,
    required String quoteId,
    String? idempotencyKey,
    String? transactionPin,
  }) async {
    final headers = await _getHeaders();
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    if (transactionPin != null && transactionPin.isNotEmpty) {
      headers['X-Transaction-Pin'] = transactionPin;
    }
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/purchase'),
        headers: headers,
        body: jsonEncode({
          'network': network,
          'type': type,
          'dataType': dataType,
          'phone': phone,
          'planId': planId,
          'quoteId': quoteId,
        }),
      ),
    );

    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 202) return data;
    final currentQuote = data['currentQuote'];
    if (response.statusCode == 409 && currentQuote is Map) {
      final quote = Map<String, dynamic>.from(currentQuote);
      final quoteId = quote['quoteId'];
      final price = quote['sellingPrice'];
      final expiry = quote['expiresAt'];
      final parsedExpiry = expiry is String ? DateTime.tryParse(expiry) : null;
      final message = data['error'];
      if (quoteId is String &&
          quoteId.isNotEmpty &&
          price is num &&
          price.isFinite &&
          price > 0 &&
          price == price.toInt() &&
          parsedExpiry != null) {
        throw PurchasePriceChangedFailure(
          message: message is String && message.isNotEmpty
              ? message
              : 'The price changed. Review the new price before confirming.',
          statusCode: response.statusCode,
          quote: PurchaseQuoteChange(
            quoteId: quoteId,
            sellingPrice: price.toInt(),
            expiresAt: parsedExpiry,
          ),
        );
      }
      throw const AppFailure.invalidResponse();
    }
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Purchase failed',
      authenticated: true,
    );
  }

  Future<PurchaseQuote> requestPurchaseQuote({
    required String planId,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/purchase/quote'),
        headers: headers,
        body: jsonEncode({'planId': planId}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 201) {
      try {
        final quote = PurchaseQuote.fromJson(data);
        if (quote.planId != planId) {
          throw const FormatException('Price quote is for another bundle.');
        }
        return quote;
      } on FormatException {
        throw const AppFailure.invalidResponse();
      }
    }
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not get the current bundle price',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> fundWallet({
    required int amount,
    required String method,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/wallet/fund'),
        headers: headers,
        body: jsonEncode({'amount': amount, 'method': method}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 202) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Wallet funding failed',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> verifyWalletFunding({
    required String reference,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/wallet/fund/verify'),
        headers: headers,
        body: jsonEncode({'reference': reference}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Payment verification failed',
      authenticated: true,
    );
  }

  /// Lists the signed-in customer's transactions.
  ///
  /// The backend returns a bare JSON array of the customer's transactions
  /// (newest first) and accepts `status` and `q` filters:
  /// `GET /api/wallet/transactions?status=All&query=`.
  ///
  /// The body is a bare array, and [ApiService._decodeMap] wraps it under
  /// the `data` key, so the list is read from there.
  Future<List<dynamic>> getTransactions({
    String status = 'All',
    String query = '',
    String type = 'All',
    DateTime? dateFrom,
    DateTime? dateTo,
    int skip = 0,
    int take = 20,
  }) async {
    final uri = Uri.parse('${AppConfig.apiUrl}/wallet/transactions').replace(
      queryParameters: {
        'status': status,
        'q': query,
        'type': type,
        'skip': skip.toString(),
        'take': take.toString(),
        if (dateFrom != null) 'dateFrom': dateFrom.toUtc().toIso8601String(),
        if (dateTo != null) 'dateTo': dateTo.toUtc().toIso8601String(),
      },
    );
    final data = await _getObject(
      uri,
      failureMessage: 'Failed to get transactions',
    );
    final transactions = data['data'];
    if (transactions is! List) throw const AppFailure.invalidResponse();
    return transactions;
  }

  /// Returns a single transaction by id.
  ///
  /// The backend scopes the lookup to the authenticated user, so a customer
  /// can only ever read their own transaction.
  Future<Map<String, dynamic>> getTransactionById(String id) {
    return _getObject(
      Uri.parse('${AppConfig.apiUrl}/transactions/$id'),
      failureMessage: 'Failed to get transaction',
    );
  }

  /// Submits a transaction report (support ticket).
  ///
  /// The backend verifies the transaction belongs to the authenticated user
  /// before persisting the report.
  Future<Map<String, dynamic>> reportTransaction({
    required String transactionId,
    required String category,
    String? message,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/transactions/report'),
        headers: headers,
        body: jsonEncode({
          'transactionId': transactionId,
          'category': category,
          'message': message,
        }),
      ),
    );

    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return data;
    }

    throw _failureFromResponse(
      response,
      data,
      fallback: 'Failed to report transaction',
      authenticated: true,
    );
  }

  Future<List<dynamic>> getTransactionReports() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/transactions/report'),
      failureMessage: 'Failed to load reports',
    );
    final reports = data['data'];
    if (reports is! List) throw const AppFailure.invalidResponse();
    return reports;
  }

  Future<Map<String, dynamic>> getMobileBootstrap() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/mobile/bootstrap'),
      failureMessage: 'Failed to load mobile app data',
    );
    if (data['profile'] is! Map ||
        data['wallet'] is! Map ||
        data['networks'] is! List ||
        data['plans'] is! List ||
        data['recentTransactions'] is! List ||
        data['paymentMethods'] is! List) {
      throw const AppFailure.invalidResponse();
    }
    return data;
  }

  Future<Map<String, dynamic>> getMobileHealth() async {
    final response = await _send(
      () => _client.get(
        Uri.parse('${AppConfig.apiUrl}/mobile/health'),
        headers: const <String, String>{
          'Accept': 'application/json',
          'X-Client-Type': 'flutter-mobile',
          'X-App-Version': '1.0.0+1',
        },
      ),
    );
    return _decodeMap(response);
  }

  Future<List<dynamic>> getNetworks() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/networks'),
      includeAuth: false,
      failureMessage: 'Failed to get networks',
    );
    final networks = data['data'];
    if (networks is! List) throw const AppFailure.invalidResponse();
    return networks;
  }

  Future<List<dynamic>> getDataPlans(String network, {String? type}) async {
    final uri = Uri.parse('${AppConfig.apiUrl}/data-plans').replace(
      queryParameters: {
        'network': network,
        if (type != null && type.isNotEmpty) 'type': type,
      },
    );
    final data = await _getObject(
      uri,
      includeAuth: false,
      failureMessage: 'Failed to get plans',
    );
    final plans = data['data'];
    if (plans is! List) throw const AppFailure.invalidResponse();
    return plans;
  }

  Future<List<dynamic>> getSupportConversations() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/support/conversations'),
      failureMessage: 'Failed to load support conversations',
    );
    final conversations = data['conversations'];
    if (conversations is! List) throw const AppFailure.invalidResponse();
    return conversations;
  }

  Future<Map<String, dynamic>> createSupportConversation({
    required String category,
    required String subject,
    required String description,
    String priority = 'Normal',
    String? transactionRef,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/support/conversations'),
        headers: headers,
        body: jsonEncode({
          'category': category,
          'subject': subject,
          'description': description,
          'priority': priority,
          if (transactionRef != null) 'transactionRef': transactionRef,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not start support conversation',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> getSupportConversation(String id) async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/support/conversations/$id'),
      failureMessage: 'Failed to load support conversation',
    );
    final conversation = data['conversation'];
    if (conversation is! Map) throw const AppFailure.invalidResponse();
    return Map<String, dynamic>.from(conversation);
  }

  Future<List<dynamic>> getSupportMessages(
    String conversationId, {
    String? cursor,
  }) async {
    final uri = Uri.parse(
            '${AppConfig.apiUrl}/support/conversations/$conversationId/messages')
        .replace(queryParameters: {
      'take': '50',
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
    });
    final data = await _getObject(
      uri,
      failureMessage: 'Failed to load support messages',
    );
    final messages = data['messages'];
    if (messages is! List) throw const AppFailure.invalidResponse();
    return messages;
  }

  Future<Map<String, dynamic>> sendSupportMessage({
    required String conversationId,
    required String body,
  }) async {
    final headers = await _getHeaders();
    final clientMessageId =
        'dn-${DateTime.now().microsecondsSinceEpoch}-${body.hashCode.toRadixString(16)}';
    final response = await _send(
      () => _client.post(
        Uri.parse(
          '${AppConfig.apiUrl}/support/conversations/$conversationId/messages',
        ),
        headers: headers,
        body: jsonEncode({
          'body': body,
          'clientMessageId': clientMessageId,
        }),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not send message',
      authenticated: true,
    );
  }

  Future<Map<String, dynamic>> updateSupportConversation({
    required String conversationId,
    required String action,
  }) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.patch(
        Uri.parse('${AppConfig.apiUrl}/support/conversations/$conversationId'),
        headers: headers,
        body: jsonEncode({'action': action}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not update support conversation',
      authenticated: true,
    );
  }

  /// Saves a phone number for the authenticated customer.
  /// Body: { phone, label }
  Future<Map<String, dynamic>> savePhone(
      {required String phone, required String label}) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.post(
        Uri.parse('${AppConfig.apiUrl}/saved-phones'),
        headers: headers,
        body: jsonEncode({'phone': phone, 'label': label}),
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not save phone number',
      authenticated: true,
    );
  }

  /// Returns all saved phone numbers for the authenticated customer.
  Future<List<dynamic>> getSavedPhones() async {
    final data = await _getObject(
      Uri.parse('${AppConfig.apiUrl}/saved-phones'),
      failureMessage: 'Failed to load saved phone numbers',
    );
    final phones = data['savedPhones'];
    if (phones is! List) throw const AppFailure.invalidResponse();
    return phones;
  }

  /// Deletes a saved phone number by its ID.
  Future<Map<String, dynamic>> deleteSavedPhone({required String id}) async {
    final headers = await _getHeaders();
    final response = await _send(
      () => _client.delete(
        Uri.parse('${AppConfig.apiUrl}/saved-phones/$id'),
        headers: headers,
      ),
    );
    final data = _decodeMap(response);
    if (response.statusCode == 200) return data;
    throw _failureFromResponse(
      response,
      data,
      fallback: 'Could not delete saved phone number',
      authenticated: true,
    );
  }

  void dispose() {
    _client.close();
  }
}
