import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/theme_provider.dart';
import '../services/user_profile_service.dart';
import 'chat_screen.dart';
import 'edit_profile_screen.dart';
import 'faq_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _kNotifPref = 'ticket_status_notifications_enabled';
  static const String _appVersion = 'Hazel Helpdesk v1.0.0';

  bool _ticketNotifEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    UserProfileService.loadCached().then((_) {
      UserProfileService.fetchProfile();
    });
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _ticketNotifEnabled = prefs.getBool(_kNotifPref) ?? true;
      });
    }
  }

  Future<void> _toggleTicketNotif(bool value) async {
    setState(() => _ticketNotifEnabled = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifPref, value);
  }

  // ── Warna adaptif (light / dark) ────────────────────────────
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardColor => Theme.of(context).cardColor;
  Color get _titleColor => Theme.of(context).colorScheme.onSurface;
  Color get _subtitleColor => Theme.of(context).colorScheme.onSurfaceVariant;
  Color get _dividerColor => Theme.of(context).dividerColor;

  void _showSnack(String message, {bool success = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? AppTheme.hazelGreen : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Aksi ────────────────────────────────────────────────────
  Future<void> _openEditProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
  }

  Future<void> _handleLogout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'logout_confirm_title'.tr(),
          style: TextStyle(fontWeight: FontWeight.bold, color: _titleColor),
        ),
        content: Text(
          'logout_confirm_desc'.tr(),
          style: TextStyle(color: _subtitleColor, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'cancel'.tr(),
              style: const TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('logout'.tr()),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await UserProfileService.clear();

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final result = await showDialog<ApiResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (result != null) {
      _showSnack(result.message, success: result.success);
    }
  }

  void _showHelpSheet() {
    final faqs = <Map<String, String>>[
      {
        'q': 'Bagaimana cara membuat tiket baru?',
        'a': 'Buka Dashboard lalu ketuk tombol "Submit Ticket", pilih '
            'kategori dan jelaskan kendala Anda secara detail.',
      },
      {
        'q': 'Bagaimana memantau status tiket?',
        'a': 'Buka menu Ticket Tracker atau ketuk tiket di Dashboard untuk '
            'melihat progres dan berdiskusi dengan teknisi.',
      },
      {
        'q': 'Kapan saya bisa memberi ulasan?',
        'a': 'Setelah tiket berstatus RESOLVED, tombol ulasan akan muncul '
            'di halaman detail tiket.',
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _iconBadge(Icons.support_agent, AppTheme.hazelGreen),
                    const SizedBox(width: 12),
                    Text(
                      'help_ask_hazel'.tr(),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...faqs.map(
                  (f) => Theme(
                    data: Theme.of(ctx).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      iconColor: AppTheme.hazelGreen,
                      collapsedIconColor: _subtitleColor,
                      title: Text(
                        f['q']!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _titleColor,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.only(bottom: 12),
                      expandedAlignment: Alignment.centerLeft,
                      children: [
                        Text(
                          f['a']!,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: _subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.hazelGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.smart_toy_outlined, size: 20),
                    label: Text(
                      'chat_with_hazel'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ChatScreen()),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FaqScreen()),
                      );
                    },
                    child: const Text(
                      'Lihat semua FAQ',
                      style: TextStyle(
                        color: AppTheme.hazelGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/icons/app_icon.png',
                width: 72,
                height: 72,
                errorBuilder: (_, _, _) => _iconBadge(
                  Icons.support_agent,
                  AppTheme.hazelGreen,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hazel Helpdesk',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _titleColor,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'v1.0.0',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.hazelGreen,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Aplikasi layanan IT Helpdesk untuk melaporkan kendala, '
              'memantau progres tiket, dan berdiskusi langsung dengan '
              'teknisi, didukung asisten AI Hazel.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: _subtitleColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '© ${DateTime.now().year} Hazel Helpdesk',
              style: TextStyle(fontSize: 11, color: _subtitleColor),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'close'.tr(),
              style: const TextStyle(color: AppTheme.hazelGreen),
            ),
          ),
        ],
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final currentLocale = context.locale;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'settings'.tr(),
          style: TextStyle(
            color: _titleColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: _cardColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: _titleColor, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.hazelGreen,
          onRefresh: UserProfileService.fetchProfile,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileCard(),
                const SizedBox(height: 24),

                // ── Preferensi ─────────────────────────────
                _sectionTitle('preferences'.tr()),
                _card([
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: _iconBadge(
                      Icons.language,
                      const Color(0xFF3B82F6),
                    ),
                    title: _tileTitle('change_language'.tr()),
                    subtitle: _tileSubtitle(
                      currentLocale.languageCode == 'id'
                          ? 'indonesian'.tr()
                          : 'english'.tr(),
                    ),
                    trailing: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: currentLocale.languageCode,
                        dropdownColor: _cardColor,
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          color: _subtitleColor,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        items: [
                          DropdownMenuItem(
                            value: 'id',
                            child: Text(
                              '🇮🇩 ID',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _titleColor,
                              ),
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'en',
                            child: Text(
                              '🇬🇧 EN',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _titleColor,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (newLang) {
                          if (newLang != null) {
                            context.setLocale(Locale(newLang));
                          }
                        },
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    secondary: _iconBadge(
                      Icons.notifications_active_outlined,
                      const Color(0xFFF59E0B),
                    ),
                    title: _tileTitle('ticket_status_notifications'.tr()),
                    subtitle: _tileSubtitle(
                      'ticket_status_notifications_desc'.tr(),
                    ),
                    value: _ticketNotifEnabled,
                    onChanged: _toggleTicketNotif,
                  ),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeProvider.themeMode,
                    builder: (context, mode, _) => SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      secondary: _iconBadge(
                        Icons.dark_mode_outlined,
                        const Color(0xFF8B5CF6),
                      ),
                      title: _tileTitle('dark_mode'.tr()),
                      subtitle: _tileSubtitle('dark_mode_desc'.tr()),
                      value: mode == ThemeMode.dark,
                      onChanged: ThemeProvider.setDarkMode,
                    ),
                  ),
                ]),
                const SizedBox(height: 24),

                // ── Akun ───────────────────────────────────
                _sectionTitle('account'.tr()),
                _card([
                  _navTile(
                    icon: Icons.lock_outline,
                    color: AppTheme.hazelGreen,
                    title: 'change_password'.tr(),
                    subtitle: 'change_password_desc'.tr(),
                    onTap: _showChangePasswordDialog,
                  ),
                  _navTile(
                    icon: Icons.logout,
                    color: const Color(0xFFE11D48),
                    title: 'logout'.tr(),
                    titleColor: const Color(0xFFE11D48),
                    onTap: _handleLogout,
                  ),
                ]),
                const SizedBox(height: 24),

                // ── Bantuan & Informasi ────────────────────
                _sectionTitle('help_info'.tr()),
                _card([
                  _navTile(
                    icon: Icons.support_agent,
                    color: const Color(0xFF0EA5E9),
                    title: 'help_ask_hazel'.tr(),
                    subtitle: 'help_ask_hazel_desc'.tr(),
                    onTap: _showHelpSheet,
                  ),
                  _navTile(
                    icon: Icons.info_outline,
                    color: const Color(0xFF64748B),
                    title: 'about_app'.tr(),
                    subtitle: _appVersion,
                    onTap: _showAboutDialog,
                  ),
                ]),
                const SizedBox(height: 32),

                Center(
                  child: Text(
                    _appVersion,
                    style: TextStyle(
                      fontSize: 12,
                      color: _subtitleColor.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Komponen ────────────────────────────────────────────────
  Widget _buildProfileCard() {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: UserProfileService.profile,
      builder: (context, profile, _) {
        final name = profile?.name ?? 'Pengguna';
        final role = profile?.role ?? 'USER';
        final email = profile?.email ?? '';
        final department = profile?.department ?? '';
        final avatarUrl = profile?.fullAvatarUrl;
        final isTech = role == 'TECHNICIAN' || role == 'ADMIN';

        return Material(
          color: _cardColor,
          borderRadius: BorderRadius.circular(16),
          elevation: 0,
          shadowColor: Colors.black12,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _openEditProfile,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor:
                            AppTheme.hazelGreen.withValues(alpha: 0.15),
                        foregroundImage: avatarUrl != null
                            ? NetworkImage(avatarUrl)
                            : null,
                        onForegroundImageError:
                            avatarUrl != null ? (_, _) {} : null,
                        child: const Icon(
                          Icons.person,
                          size: 36,
                          color: AppTheme.hazelGreen,
                        ),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppTheme.hazelGreen,
                            shape: BoxShape.circle,
                            border: Border.all(color: _cardColor, width: 2),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: _titleColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isTech
                                    ? AppTheme.hazelGreen
                                        .withValues(alpha: 0.15)
                                    : (_isDark
                                        ? const Color(0xFF2C2C2C)
                                        : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                role,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isTech
                                      ? const Color(0xFF0F766E)
                                      : _subtitleColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _profileInfoRow(
                          Icons.email_outlined,
                          email.isNotEmpty ? email : '-',
                        ),
                        const SizedBox(height: 3),
                        _profileInfoRow(
                          Icons.apartment_outlined,
                          department.isNotEmpty
                              ? department
                              : 'department_empty'.tr(),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: _isDark
                        ? const Color(0xFF6B7280)
                        : const Color(0xFFCBD5E1),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _profileInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 13, color: _subtitleColor),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: _subtitleColor),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: Color(0xFF94A3B8),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          Divider(
            height: 1,
            indent: 68,
            endIndent: 16,
            color: _dividerColor,
          ),
        );
      }
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: _isDark
            ? Border.all(color: _dividerColor, width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(children: items),
      ),
    );
  }

  Widget _iconBadge(IconData icon, Color color, {double size = 20}) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: size),
    );
  }

  Widget _tileTitle(String text, {Color? color}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: color ?? _titleColor,
      ),
    );
  }

  Widget _tileSubtitle(String text) {
    return Text(text, style: TextStyle(fontSize: 12, color: _subtitleColor));
  }

  Widget _navTile({
    required IconData icon,
    required Color color,
    required String title,
    String? subtitle,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _iconBadge(icon, color),
      title: _tileTitle(title, color: titleColor),
      subtitle: subtitle != null ? _tileSubtitle(subtitle) : null,
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 14,
        color: _isDark ? const Color(0xFF6B7280) : const Color(0xFFCBD5E1),
      ),
      onTap: onTap,
    );
  }
}

/// Dialog Ubah Kata Sandi dengan tombol show/hide untuk tiap field.
class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await UserProfileService.changePassword(
      oldPassword: _oldController.text,
      newPassword: _newController.text,
      confirmPassword: _confirmController.text,
    );

    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context, result);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppTheme.navySlate;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: AppTheme.hazelGreen),
          const SizedBox(width: 10),
          Text(
            'change_password'.tr(),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: titleColor,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _passwordField(
                controller: _oldController,
                label: 'old_password'.tr(),
                visible: _showOld,
                onToggle: () => setState(() => _showOld = !_showOld),
                isDark: isDark,
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Kata sandi lama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 14),
              _passwordField(
                controller: _newController,
                label: 'new_password'.tr(),
                visible: _showNew,
                onToggle: () => setState(() => _showNew = !_showNew),
                isDark: isDark,
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Kata sandi baru wajib diisi';
                  }
                  if (v.length < 6) return 'Minimal 6 karakter';
                  if (v == _oldController.text) {
                    return 'Harus berbeda dari kata sandi lama';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              _passwordField(
                controller: _confirmController,
                label: 'confirm_new_password'.tr(),
                visible: _showConfirm,
                onToggle: () => setState(() => _showConfirm = !_showConfirm),
                isDark: isDark,
                validator: (v) => v != _newController.text
                    ? 'Konfirmasi kata sandi tidak cocok'
                    : null,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: Text(
            'cancel'.tr(),
            style: const TextStyle(color: Color(0xFF94A3B8)),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.hazelGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text('save'.tr()),
        ),
      ],
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
    required bool isDark,
    String? Function(String?)? validator,
  }) {
    final fill = isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8FAFC);
    final border = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFE2E8F0);
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      validator: validator,
      style: TextStyle(
        fontSize: 14,
        color: isDark ? Colors.white : AppTheme.navySlate,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
        prefixIcon: const Icon(
          Icons.key_outlined,
          size: 20,
          color: AppTheme.hazelGreen,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            size: 20,
            color: const Color(0xFF94A3B8),
          ),
          onPressed: onToggle,
        ),
        filled: true,
        fillColor: fill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.hazelGreen, width: 1.5),
        ),
      ),
    );
  }
}
