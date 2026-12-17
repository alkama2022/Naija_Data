import 'package:data_naija_app/app.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/theme/app_theme.dart';
import 'package:data_naija_app/core/utils/auth_service.dart';
import 'package:data_naija_app/core/utils/connectivity_service.dart';
import 'package:data_naija_app/core/utils/storage_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:data_naija_app/presentation/widgets/loading_view.dart';
import 'package:data_naija_app/presentation/widgets/retry_view.dart';
import 'package:flutter/material.dart';

enum _BootstrapStatus { loading, offline, failed, ready }

/// Starts the app with a visible loading state instead of a blank screen.
///
/// Restores local preferences and validates the server session before showing
/// authenticated screens.
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({
    super.key,
    this.connectivity,
    @visibleForTesting this.initializeLocalState,
  });

  /// Injectable connectivity for tests.
  final ConnectivityService? connectivity;

  /// Replaces the local-storage/repository initialisation in tests.
  final Future<void> Function()? initializeLocalState;

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  _BootstrapStatus _status = _BootstrapStatus.loading;
  String _errorMessage = '';
  bool _starting = false;
  bool _retrying = false;
  bool _localReady = false;

  ConnectivityService get _connectivity =>
      widget.connectivity ?? ConnectivityService.instance;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    _retrying = true;

    if (mounted) {
      setState(() {
        _status = _BootstrapStatus.loading;
        _errorMessage = '';
      });
    }

    try {
      if (!_localReady) {
        if (widget.initializeLocalState != null) {
          await widget.initializeLocalState!();
        } else {
          await Future.wait([
            StorageService.init(),
            AuthService.init(),
          ]);
          appStore.restore();
          // Load persisted Remember Me credentials so the sign-in screen can
          // pre-fill and biometric sign-in works. Only clear customer *wallet*
          // data when no token is present (unsigned-out session).
          await appStore.loadRememberedCredentials();
        }
        _localReady = true;
      }

      final online = await _connectivity.hasConnection(force: true);
      if (!online) {
        if (mounted) {
          setState(() => _status = _BootstrapStatus.offline);
        }
        return;
      }

      final token = AuthService.token;
      if (token != null && token.isNotEmpty) {
        try {
          final api = ApiService();
          final results = await Future.wait([
            api.verifySession(),
            api.getCurrentUser(),
          ]);
          final profile = results[1] as Map<String, dynamic>;
          final user = profile['user'];
          if (user is! Map) {
            throw const AppFailure.invalidResponse();
          }
          final userMap = Map<String, dynamic>.from(user);
          appStore.setKycVerified(userMap['kycVerified'] == true);
          // Respect server-side security preferences so toggles survive restarts.
          appStore.setFingerprintEnabled(userMap['fingerprintEnabled'] == true);
          appStore.setBalanceHidden(userMap['balanceHidden'] == true);
          appRepository.syncBackendWalletAndTransaction(
            newBalance: (userMap['balance'] as num?)?.toInt(),
          );
          await AuthService.saveUser(userMap);
          appStore.setSignedIn(true);
        } on AppFailure catch (failure) {
          if (failure.isUnauthorized) {
            // Token rejected: clear only the session and wallet — keep
            // Remember Me credentials so auto sign-in can recover.
            await AuthService.clearAuth();
            await _clearSessionData();
          } else {
            rethrow;
          }
        }
      } else {
        // No token: clear wallet data but preserve Remember Me credentials.
        await _clearSessionData();
        appStore.setSignedIn(false);

        // Auto sign-in with remembered credentials if available.
        if (appStore.rememberedPhone != null &&
            appStore.rememberedPassword != null &&
            appStore.rememberedPhone!.isNotEmpty &&
            appStore.rememberedPassword!.isNotEmpty) {
          await _tryAutoSignIn();
        }
      }

      if (mounted) {
        setState(() => _status = _BootstrapStatus.ready);
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        if (failure.isOffline) {
          _status = _BootstrapStatus.offline;
        } else {
          _status = _BootstrapStatus.failed;
          _errorMessage = failure.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = _BootstrapStatus.failed;
        _errorMessage = 'We could not finish loading the app. Please try again.';
      });
    } finally {
      _starting = false;
      _retrying = false;
    }
  }

  /// Signs in automatically with the remembered phone + password and
  /// navigates the app to the signed-in state.
  Future<void> _tryAutoSignIn() async {
    try {
      final phone = appStore.rememberedPhone!;
      final password = appStore.rememberedPassword!;
      final api = ApiService();
      final result = await api.signIn(phone, password);
      final user = result['user'];
      final userMap =
          user is Map ? Map<String, dynamic>.from(user) : <String, dynamic>{};
      appStore.setKycVerified(userMap['kycVerified'] == true);
      appStore.setFingerprintEnabled(userMap['fingerprintEnabled'] == true);
      appStore.setBalanceHidden(userMap['balanceHidden'] == true);
      appRepository.syncBackendWalletAndTransaction(
        newBalance: (userMap['balance'] as num?)?.toInt(),
      );
      appStore.setSignedIn(true);
    } catch (_) {
      // Auto sign-in is best-effort; if it fails the user signs in manually.
    }
  }

  /// Clears wallet/transaction state without touching Remember Me credentials
  /// or security preferences.
  Future<void> _clearSessionData() async {
    await appRepository.clearCustomerData();
    await autoBuyRepository.clearCustomerData();
  }

  @override
  Widget build(BuildContext context) {
    if (_status == _BootstrapStatus.ready) {
      return const DataNaijaApp();
    }

    final Widget content;
    switch (_status) {
      case _BootstrapStatus.loading:
        content = const LoadingView();
      case _BootstrapStatus.offline:
        content = RetryView(
          message: AppFailure.noInternetMessage,
          onRetry: _start,
          retrying: _retrying,
        );
      case _BootstrapStatus.failed:
        content = RetryView(
          title: 'Could not load DataNaija',
          message: _errorMessage,
          icon: Icons.cloud_off_rounded,
          onRetry: _start,
          retrying: _retrying,
        );
      case _BootstrapStatus.ready:
        content = const LoadingView();
    }

    return MaterialApp(
      title: 'DataNaija',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: content,
    );
  }
}
