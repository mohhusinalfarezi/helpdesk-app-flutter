import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:helpdesk_app/config/api_config.dart';

/// Model profil pengguna yang sedang login.
class UserProfile {
  final String name;
  final String email;
  final String role;
  final String department;
  final String? avatarUrl;

  const UserProfile({
    required this.name,
    required this.email,
    required this.role,
    required this.department,
    this.avatarUrl,
  });

  UserProfile copyWith({
    String? name,
    String? email,
    String? role,
    String? department,
    String? avatarUrl,
  }) {
    return UserProfile(
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      department: department ?? this.department,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  /// URL avatar lengkap (menggabungkan `ApiConfig.baseUrl` bila relatif).
  String? get fullAvatarUrl => UserProfileService.resolveAvatarUrl(avatarUrl);
}

/// Hasil operasi API sederhana (sukses / pesan error).
class ApiResult {
  final bool success;
  final String message;

  const ApiResult(this.success, this.message);
}

/// Service profil pengguna: fetch, update, upload avatar & ubah kata sandi.
///
/// State profil dibagikan lewat [profile] agar layar Pengaturan dan
/// Edit Profil selalu sinkron.
class UserProfileService {
  UserProfileService._();

  static const String _kName = 'user_name';
  static const String _kRole = 'user_role';
  static const String _kEmail = 'user_email';
  static const String _kDepartment = 'user_department';
  static const String _kAvatar = 'user_avatar_url';

  static final ValueNotifier<UserProfile?> profile =
      ValueNotifier<UserProfile?>(null);

  // ── Helpers ─────────────────────────────────────────────────
  static String? resolveAvatarUrl(String? raw) {
    if (raw == null) return null;
    final url = raw.trim();
    if (url.isEmpty || url.toLowerCase() == 'null') return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    final base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1)
        : ApiConfig.baseUrl;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  static Future<String> _getCleanToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token') ?? '';
    return token.startsWith('Bearer ')
        ? token.substring(7).trim()
        : token.trim();
  }

  static String _normalizeRole(String raw) {
    var role = raw.trim().toUpperCase();
    if (role.startsWith('ROLE_')) role = role.substring(5);
    return role.isEmpty ? 'USER' : role;
  }

  static String _extractError(http.Response response, String fallback) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map) {
        final msg = data['message'] ?? data['error'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString();
        }
      }
    } catch (_) {
      if (response.body.trim().isNotEmpty &&
          response.body.trim().length < 200) {
        return response.body.trim();
      }
    }
    return '$fallback (HTTP ${response.statusCode})';
  }

  static Map<String, dynamic>? _unwrap(dynamic decoded) {
    if (decoded is! Map) return null;
    if (decoded['data'] is Map) {
      return Map<String, dynamic>.from(decoded['data']);
    }
    if (decoded['user'] is Map) {
      return Map<String, dynamic>.from(decoded['user']);
    }
    return Map<String, dynamic>.from(decoded);
  }

  static UserProfile _mergeFromJson(
    Map<String, dynamic> json,
    UserProfile current,
  ) {
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
      return null;
    }

    final dept = json['department'] is Map
        ? (json['department']['name']?.toString())
        : pick(['department', 'division', 'divisi', 'departemen']);

    return UserProfile(
      name: pick(['name', 'fullName', 'full_name', 'username']) ??
          current.name,
      email: pick(['email']) ?? current.email,
      role: _normalizeRole(pick(['role']) ?? current.role),
      department: dept ?? current.department,
      avatarUrl:
          pick(['avatarUrl', 'avatar_url', 'avatar', 'photoUrl']) ??
              current.avatarUrl,
    );
  }

  static Future<void> _persist(UserProfile p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kName, p.name);
    await prefs.setString(_kRole, p.role);
    await prefs.setString(_kEmail, p.email);
    await prefs.setString(_kDepartment, p.department);
    if (p.avatarUrl != null) {
      await prefs.setString(_kAvatar, p.avatarUrl!);
    } else {
      await prefs.remove(_kAvatar);
    }
  }

  // ── Public API ──────────────────────────────────────────────

  /// Muat profil dari cache lokal (cepat, tanpa jaringan).
  static Future<UserProfile> loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = UserProfile(
      name: prefs.getString(_kName) ?? 'Pengguna',
      email: prefs.getString(_kEmail) ?? '',
      role: _normalizeRole(prefs.getString(_kRole) ?? 'USER'),
      department: prefs.getString(_kDepartment) ?? '',
      avatarUrl: prefs.getString(_kAvatar),
    );
    profile.value = cached;
    return cached;
  }

  /// Ambil profil terbaru dari `GET /api/users/me`.
  static Future<UserProfile> fetchProfile() async {
    final current = profile.value ?? await loadCached();
    try {
      final token = await _getCleanToken();
      if (token.isEmpty) return current;

      final res = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/users/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (res.statusCode == 200) {
        final json = _unwrap(jsonDecode(res.body));
        if (json != null) {
          final updated = _mergeFromJson(json, current);
          profile.value = updated;
          await _persist(updated);
          return updated;
        }
      }
    } catch (e) {
      debugPrint('Gagal memuat profil: $e');
    }
    return current;
  }

  /// Perbarui profil via `PUT /api/users/me`.
  static Future<ApiResult> updateProfile({
    required String name,
    required String email,
    required String department,
  }) async {
    try {
      final token = await _getCleanToken();
      if (token.isEmpty) {
        return const ApiResult(false, 'Sesi login tidak valid.');
      }

      final res = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/api/users/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': name,
          'email': email,
          'department': department,
        }),
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        final current = profile.value ?? await loadCached();
        UserProfile updated = current.copyWith(
          name: name,
          email: email,
          department: department,
        );
        try {
          final json = _unwrap(jsonDecode(res.body));
          if (json != null) updated = _mergeFromJson(json, updated);
        } catch (_) {}
        profile.value = updated;
        await _persist(updated);
        return const ApiResult(true, 'Profil berhasil diperbarui.');
      }
      return ApiResult(false, _extractError(res, 'Gagal memperbarui profil'));
    } catch (e) {
      return ApiResult(false, 'Kesalahan jaringan: $e');
    }
  }

  /// Upload foto profil via `POST /api/users/me/avatar` (multipart `file`).
  static Future<ApiResult> uploadAvatar(String filePath) async {
    try {
      final token = await _getCleanToken();
      if (token.isEmpty) {
        return const ApiResult(false, 'Sesi login tidak valid.');
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/api/users/me/avatar'),
      )
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(await http.MultipartFile.fromPath('file', filePath));

      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);

      if (res.statusCode == 200 || res.statusCode == 201) {
        String? newUrl;
        try {
          final decoded = jsonDecode(res.body);
          final json = _unwrap(decoded);
          newUrl = json?['avatarUrl']?.toString() ??
              json?['avatar_url']?.toString() ??
              json?['url']?.toString();
        } catch (_) {
          final body = res.body.trim();
          if (body.isNotEmpty && !body.startsWith('{')) newUrl = body;
        }

        if (newUrl != null && newUrl.isNotEmpty) {
          final current = profile.value ?? await loadCached();
          final updated = current.copyWith(avatarUrl: newUrl);
          profile.value = updated;
          await _persist(updated);
        } else {
          await fetchProfile();
        }
        return const ApiResult(true, 'Foto profil berhasil diperbarui.');
      }
      return ApiResult(false, _extractError(res, 'Gagal mengunggah foto'));
    } catch (e) {
      return ApiResult(false, 'Kesalahan jaringan: $e');
    }
  }

  /// Ubah kata sandi via `PUT /api/users/me/password`.
  static Future<ApiResult> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      final token = await _getCleanToken();
      if (token.isEmpty) {
        return const ApiResult(false, 'Sesi login tidak valid.');
      }

      final res = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/api/users/me/password'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'oldPassword': oldPassword,
          'newPassword': newPassword,
          'confirmPassword': confirmPassword,
        }),
      );

      if (res.statusCode == 200 || res.statusCode == 204) {
        return const ApiResult(true, 'Kata sandi berhasil diubah.');
      }
      return ApiResult(false, _extractError(res, 'Gagal mengubah kata sandi'));
    } catch (e) {
      return ApiResult(false, 'Kesalahan jaringan: $e');
    }
  }

  /// Bersihkan cache profil (dipakai saat logout).
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in [_kName, _kRole, _kEmail, _kDepartment, _kAvatar]) {
      await prefs.remove(k);
    }
    profile.value = null;
  }
}
