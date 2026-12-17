import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';
  // Remember Me stores the phone only — NEVER the raw password.
  // Auto sign-in uses the saved token; if the token is expired the user
  // signs in manually. The phone is kept only for pre-filling the form.
  static const String _rememberedPhoneKey = 'remembered_phone';

  static String? _token;
  static final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static String? get token => _token;

  static Future<void> init() async {
    _token = await _secureStorage.read(key: _tokenKey);
  }

  static Future<void> saveToken(String token) async {
    _token = token;
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    await _secureStorage.write(key: _userKey, value: jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getUser() async {
    final userStr = await _secureStorage.read(key: _userKey);
    if (userStr == null) return null;
    return jsonDecode(userStr) as Map<String, dynamic>;
  }

  static Future<void> clearAuth() async {
    _token = null;
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _userKey);
  }

  static Map<String, String> get authHeaders {
    if (_token == null) return {};
    return {'Authorization': 'Bearer $_token'};
  }

  // ── Remember Me – phone only (no password stored) ────────────────

  /// Saves the phone number for Remember Me form pre-filling.
  /// The password is never persisted; authentication uses the JWT token.
  static Future<void> saveRememberedCredentials({
    required String phone,
    // password parameter accepted for API compatibility but discarded
    String? password,
  }) async {
    await _secureStorage.write(key: _rememberedPhoneKey, value: phone);
  }

  /// Returns the remembered phone number, or null if none is saved.
  static Future<Map<String, String>?> getRememberedCredentials() async {
    final phone = await _secureStorage.read(key: _rememberedPhoneKey);
    if (phone == null || phone.isEmpty) return null;
    // Return only the phone; callers that expected a password will get null.
    return {'phone': phone};
  }

  /// Clears Remember Me data.
  static Future<void> clearRememberedCredentials() async {
    await _secureStorage.delete(key: _rememberedPhoneKey);
  }
}
