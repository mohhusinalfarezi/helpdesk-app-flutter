import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/hazel_animated_logo.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'technician_dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _startNavigationTimer();
  }

  void _startNavigationTimer() {
    _navigationTimer = Timer(const Duration(seconds: 2), _checkAuthAndNavigate);
  }

  String _extractRoleFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length >= 2) {
        final payloadPart = parts[1];
        final normalized = base64Url.normalize(payloadPart);
        final decodedBytes = base64Url.decode(normalized);
        final decodedString = utf8.decode(decodedBytes);
        final Map<String, dynamic> payloadMap = jsonDecode(decodedString);

        dynamic rawRole = payloadMap['role'] ??
            payloadMap['roles'] ??
            payloadMap['authorities'] ??
            payloadMap['roleName'];

        if (rawRole is List && rawRole.isNotEmpty) {
          rawRole = rawRole.first;
        }

        if (rawRole != null) {
          String roleStr = rawRole.toString().trim().toUpperCase();
          if (roleStr.startsWith('ROLE_')) {
            roleStr = roleStr.substring(5);
          }
          return roleStr;
        }
      }
    } catch (_) {}
    return 'USER';
  }

  bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length < 2) return true;
      final normalized = base64Url.normalize(parts[1]);
      final decodedBytes = base64Url.decode(normalized);
      final payload = jsonDecode(utf8.decode(decodedBytes));
      if (payload is Map && payload.containsKey('exp')) {
        final exp = payload['exp'];
        if (exp is int) {
          final expiryDate = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
          return DateTime.now().isAfter(expiryDate);
        }
      }
    } catch (_) {
      return true;
    }
    return false;
  }

  Future<void> _checkAuthAndNavigate() async {
    if (!mounted) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt_token');

      if (token == null || token.trim().isEmpty || _isJwtExpired(token)) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
        return;
      }

      // Ambil role dari SharedPreferences atau ekstrak dari JWT
      String role = prefs.getString('user_role') ?? '';
      if (role.isEmpty) {
        role = _extractRoleFromJwt(token);
      } else {
        role = role.trim().toUpperCase();
        if (role.startsWith('ROLE_')) {
          role = role.substring(5);
        }
      }

      if (!mounted) return;

      if (role == 'TECHNICIAN' || role == 'ADMIN') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const TechnicianDashboardScreen(),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              // Logo animasi Hazel
              const HazelAnimatedLogo(size: 150),
              const SizedBox(height: 28),
              // Judul Aplikasi
              Text(
                'Hazel Helpdesk',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              // Subtitle
              Text(
                'Asisten IT Cerdas',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              // Indikator loading halus di bagian bawah
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xCC48CEA4),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
