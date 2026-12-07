import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';
  static const String _rememberedPhoneKey = 'remembered_phone';
  static const String _rememberedPasswordKey = 'remembered_password';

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

  // ── Remember Me credentials (encrypted, local only) ──

  /// Saves the phone and password for the Remember Me feature.
  static Future<void> saveRememberedCredentials({
    required String phone,
    required String password,
  }) async {
    await _secureStorage.write(key: _rememberedPhoneKey, value: phone);
    await _secureStorage.write(key: _rememberedPasswordKey, value: password);
  }

  /// Returns the remembered phone and password, or null if none are saved.
  static Future<Map<String, String>?> getRememberedCredentials() async {
    final phone = await _secureStorage.read(key: _rememberedPhoneKey);
    final password = await _secureStorage.read(key: _rememberedPasswordKey);
    if (phone == null || password == null) return null;
    return {'phone': phone, 'password': password};
  }

  /// Clears saved Remember Me credentials.
  static Future<void> clearRememberedCredentials() async {
    await _secureStorage.delete(key: _rememberedPhoneKey);
    await _secureStorage.delete(key: _rememberedPasswordKey);
  }
}
