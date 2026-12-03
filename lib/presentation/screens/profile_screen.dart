import 'package:data_naija_app/core/constants/app_constants.dart';
import 'package:data_naija_app/core/errors/app_failure.dart';
import 'package:data_naija_app/core/utils/auth_service.dart';
import 'package:data_naija_app/data/services/api_service.dart';
import 'package:data_naija_app/presentation/routes/app_routes.dart';
import 'package:data_naija_app/presentation/widgets/app_card.dart';
import 'package:data_naija_app/presentation/widgets/app_logo.dart';
import 'package:data_naija_app/presentation/widgets/app_store.dart';
import 'package:flutter/material.dart';

/// Profile screen — user info, menu rows, sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _fullName = '';
  String _email = '';
  String _phone = '';
  bool _loadingProfile = true;
  String? _profileError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ApiService().getCurrentUser();
      final user = profile['user'];
      if (user is! Map) throw const AppFailure.invalidResponse();
      final userMap = Map<String, dynamic>.from(user);
      await AuthService.saveUser(userMap);
      if (mounted) {
        setState(() {
          _fullName = userMap['fullName']?.toString() ?? '';
          _email = userMap['email']?.toString() ?? '';
          _phone = userMap['phone']?.toString() ?? '';
          _profileError = null;
          _loadingProfile = false;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() {
          _profileError = failure.message;
          _loadingProfile = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _profileError = 'Could not load your profile. Please retry.';
          _loadingProfile = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = _fullName.trim().isEmpty
        ? (_phone.isNotEmpty ? _phone.substring(0, 1).toUpperCase() : 'DN')
        : _fullName.trim().split(RegExp(r'\s+')).take(2).map((part) {
            return part.isEmpty ? '' : part.substring(0, 1).toUpperCase();
          }).join();
    final displayName = _loadingProfile
        ? 'Loading profile...'
        : _fullName.trim().isEmpty
            ? (_phone.isEmpty ? 'DataNaija Customer' : _phone)
            : _fullName;
    final displayEmail = _email.isEmpty ? _phone : _email;
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 10),
              Row(
                children: [
                  BackButton(
                    onPressed: () {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pushNamedAndRemoveUntil(
                          AppRoutes.home,
                          (route) => route.isFirst,
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Profile',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: kTextPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_profileError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      Text(
                        _profileError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF9B1C12)),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _loadingProfile = true);
                          _loadProfile();
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A7A4C),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: kTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            displayEmail,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: kTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(0),
                child: Column(
                  children: [
                    _menuRow('Auto-Buy', 'Automate your data purchases', () {
                      Navigator.of(context).pushNamed(AppRoutes.autoBuyList);
                    }),
                    const Divider(height: 1),
                    _menuRow(
                        'Security', 'Change your account security settings',
                        () {
                      Navigator.of(context).pushNamed(AppRoutes.security);
                    }),
                    const Divider(height: 1),
                    _menuRow('My Referral', 'Earn bonuses by referring friends',
                        () {
                      Navigator.of(context).pushNamed(AppRoutes.referral);
                    }),
                    const Divider(height: 1),
                    _menuRow('Notifications', 'Manage your notifications', () {
                      Navigator.of(context).pushNamed(AppRoutes.notifications);
                    }),
                    const Divider(height: 1),
                    _menuRow('Help & Support', 'Get help from our support team',
                        () {
                      Navigator.of(context).pushNamed(AppRoutes.help);
                    }),
                    const Divider(height: 1),
                    _menuRow('FAQs', 'Frequently asked questions', () {
                      Navigator.of(context).pushNamed(AppRoutes.help);
                    }),
                    const Divider(height: 1),
                    _menuRow('About DataNaija', 'DataNaija v1.0', () {
                      showAboutDialog(
                        context: context,
                        applicationName: 'DataNaija',
                        applicationVersion: '1.0.0+1',
                        applicationIcon: const AppLogo(size: 48),
                        children: const [
                          Text(
                            'DataNaija provides authenticated data purchase and wallet services.',
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.all(kPagePadding),
                child: OutlinedButton(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    String? signOutWarning;
                    try {
                      await ApiService().logout();
                    } on AppFailure catch (failure) {
                      signOutWarning = failure.message;
                    } catch (_) {
                      signOutWarning =
                          'Signed out on this device. The server could not be reached.';
                    } finally {
                      await AuthService.clearAuth();
                      appStore.clearCustomerData();
                      await appRepository.clearCustomerData();
                      await autoBuyRepository.clearCustomerData();
                    }
                    if (!context.mounted) return;
                    if (signOutWarning != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(signOutWarning)),
                      );
                    }
                    navigator.pushNamedAndRemoveUntil(
                        AppRoutes.signIn, (route) => false);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC0352B),
                    side: const BorderSide(
                      width: 1.5,
                      color: Color(0xFFE9A9A3),
                    ),
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Sign Out'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuRow(String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: kTextPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: kTextMuted,
        ),
      ),
      trailing: const Text(
        '›',
        style: TextStyle(
          fontSize: 14,
          color: kTextMuted,
        ),
      ),
      onTap: onTap,
    );
  }
}
