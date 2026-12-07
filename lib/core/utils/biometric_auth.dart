import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Wrapper around [local_auth] so the rest of the app doesn't depend on it
/// directly. Makes it easy to mock in tests and to handle platform
/// differences in one place.
class BiometricAuth {
  BiometricAuth._();
  static final BiometricAuth instance = BiometricAuth._();

  final LocalAuthentication _auth = LocalAuthentication();

  /// Whether the device supports biometric authentication (fingerprint,
  /// Face ID, etc.).
  Future<bool> get isDeviceSupported async {
    try {
      return await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// The list of biometric types available on this device.
  Future<List<BiometricType>> get availableBiometrics async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return const <BiometricType>[];
    }
  }

  /// Human-readable name for the best available biometric.
  Future<String> get biometricName async {
    final types = await availableBiometrics;
    if (types.contains(BiometricType.face)) return 'Face ID';
    if (types.contains(BiometricType.fingerprint)) return 'Fingerprint';
    if (types.contains(BiometricType.iris)) return 'Iris';
    return 'Biometrics';
  }

  /// Prompts the user to authenticate with biometrics.
  ///
  /// Returns `true` when authentication succeeded, `false` when it failed or
  /// was cancelled.
  Future<bool> authenticate({
    required String localizedReason,
    bool persistAcrossBackgrounding = true,
  }) async {
    try {
      final didAuthenticate = await _auth.authenticate(
        localizedReason: localizedReason,
        persistAcrossBackgrounding: persistAcrossBackgrounding,
      );
      return didAuthenticate;
    } on PlatformException catch (e) {
      debugPrint('BiometricAuth error: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('BiometricAuth error: $e');
      return false;
    }
  }
}
