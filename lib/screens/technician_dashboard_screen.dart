import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'announcements_screen.dart';
import 'knowledge_base_screen.dart';
import 'login_screen.dart';
import 'ticket_chat_screen.dart';
import 'ticket_detail_screen.dart';
import 'manage_assets_screen.dart';
import 'package:helpdesk_app/config/api_config.dart';

class TechnicianDashboardScreen extends StatefulWidget {
  const TechnicianDashboardScreen({super.key});

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends State<TechnicianDashboardScreen> {
  bool _isLoading = true;
  String _errorMessage = '';
  List<Map<String, dynamic>> _tickets = [];
  String _userName = 'Teknisi IT';
  String _selectedFilter = 'ALL'; // ALL, OPEN, IN_PROGRESS, RESOLVED

  @override
  void initState() {
    super.initState();
    _loadUser();
    _fetchTickets();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _userName = prefs.getString('user_name') ?? 'Teknisi IT';
      });
    }
  }

  Future<void> _logout(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('user_name');
    await prefs.remove('user_role');

    if (context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  Future<void> _fetchTickets() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt_token') ?? '';

      if (token.isEmpty) {
        setState(() {
          _errorMessage = 'Sesi login tidak valid. Silakan login ulang.';
          _isLoading = false;
        });
        return;
      }

      final cleanToken = token.startsWith('Bearer ')
          ? token.substring(7).trim()
          : token.trim();

      // Coba ambil dari /api/tickets/all (endpoint seluruh tiket untuk dashboard)
      http.Response response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/tickets/all'),
        headers: {
          'Authorization': 'Bearer $cleanToken',
          'Content-Type': 'application/json',
        },
      );

      // Fallback jika /all tidak tersedia (misal 403 atau 404), gunakan /my-tickets
      if (response.statusCode != 200) {
        response = await http.get(
          Uri.parse('${ApiConfig.baseUrl}/api/tickets/my-tickets'),
          headers: {
            'Authorization': 'Bearer $cleanToken',
            'Content-Type': 'application/json',
          },
        );
      }

      if (response.statusCode == 200) {
        final dynamic rawData = jsonDecode(response.body);
        List<dynamic> list = [];
        if (rawData is List) {
          list = rawData;
        } else if (rawData is Map && rawData['data'] is List) {
          list = rawData['data'];
        }

        final parsedTickets = list.map<Map<String, dynamic>>((t) {
          final id = t['ticketId']?.toString() ?? t['id']?.toString() ?? '-';
          final desc = t['description']?.toString() ??
              t['problem']?.toString() ??
              'Tidak ada deskripsi';

          // Ambil nama customer / pelapor
          String customerName = 'Pelanggan';
          if (t['customerName'] != null) {
            customerName = t['customerName'].toString();
          } else if (t['customer'] is Map) {
            customerName = t['customer']['fullName']?.toString() ??
                t['customer']['name']?.toString() ??
                'Pelanggan';
          }

          // Ambil kategori
          String category = 'Umum';
          if (t['categoryName'] != null) {
            category = t['categoryName'].toString();
          } else if (t['category'] is Map) {
            category = t['category']['categoryName']?.toString() ??
                t['category']['name']?.toString() ??
                'Umum';
          }

          final status = (t['currentStatus']?.toString() ??
                  t['status']?.toString() ??
                  'OPEN')
              .trim()
              .toUpperCase();

          final rawDate = t['reportDate'] ??
              t['createdAt'] ??
              t['created_at'] ??
              t['report_date'] ??
              t['date'] ??
              t['timestamp'];

          final dynamic rawRating = t['rating'];
          final int? rating = (rawRating is num)
              ? rawRating.toInt()
              : int.tryParse(rawRating?.toString() ?? '');
          final String? feedback = t['feedback']?.toString();

          return {
            'id': id,
            'customerName': customerName,
            'description': desc,
            'category': category,
            'status': status,
            'formattedDate': _formatDate(rawDate),
            'rating': rating,
            'feedback': feedback,
          };
        }).toList();

        if (mounted) {
          setState(() {
            _tickets = parsedTickets;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage =
                'Gagal memuat tiket (Status HTTP ${response.statusCode})';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Terjadi kesalahan jaringan: $e';
          _isLoading = false;
        });
      }
    }
  }

  String _formatDate(dynamic rawDate) {
    if (rawDate == null) {
      final now = DateTime.now();
      return '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    }
    final dateStr = rawDate.toString().trim();
    if (dateStr.isEmpty) return 'Baru saja';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }

  Future<void> _updateTicketStatus(String ticketId, String newStatus) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token') ?? '';
    final cleanToken = token.startsWith('Bearer ')
        ? token.substring(7).trim()
        : token.trim();

    try {
      final response = await http.patch(
        Uri.parse('${ApiConfig.baseUrl}/api/tickets/$ticketId/status'),
        headers: {
          'Authorization': 'Bearer $cleanToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'status': newStatus}),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 204) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status tiket #$ticketId diperbarui ke $newStatus'),
            backgroundColor: const Color(0xFF48CEA4),
            duration: const Duration(seconds: 2),
          ),
        );
        _fetchTickets();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal update status (HTTP ${response.statusCode})',
            ),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui status: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _showUpdateStatusSheet(
    BuildContext context,
    Map<String, dynamic> ticket,
  ) {
    final String ticketId = ticket['id'] ?? '-';
    final String currentStatus = ticket['status'] ?? 'OPEN';

    final options = [
      {
        'key': 'OPEN',
        'label': 'Open (Baru)',
        'color': const Color(0xFF3B82F6),
        'icon': Icons.fiber_new,
      },
      {
        'key': 'IN_PROGRESS',
        'label': 'In Progress (Sedang Dikerjakan)',
        'color': const Color(0xFFF59E0B),
        'icon': Icons.autorenew,
      },
      {
        'key': 'RESOLVED',
        'label': 'Resolved (Selesai Ditangani)',
        'color': const Color(0xFF48CEA4),
        'icon': Icons.check_circle_outline,
      },
      {
        'key': 'CLOSED',
        'label': 'Closed (Tiket Ditutup)',
        'color': const Color(0xFF64748B),
        'icon': Icons.lock_outline,
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.outline,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Perbarui Status #$ticketId',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(ctx).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Status saat ini: $currentStatus',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: Theme.of(ctx).dividerColor),
                const SizedBox(height: 8),
                ...options.map((opt) {
                  final String key = opt['key'] as String;
                  final String label = opt['label'] as String;
                  final Color color = opt['color'] as Color;
                  final IconData icon = opt['icon'] as IconData;
                  final bool isCurrent = key == currentStatus;

                  return Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? color.withValues(alpha: isDark ? 0.2 : 0.08)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: isDark ? 0.22 : 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      title: Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isCurrent ? FontWeight.bold : FontWeight.w500,
                          color: isCurrent
                              ? color
                              : Theme.of(ctx).colorScheme.onSurface,
                        ),
                      ),
                      trailing: isCurrent
                          ? Icon(Icons.check_circle, color: color, size: 20)
                          : Icon(
                              Icons.chevron_right,
                              color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                              size: 18,
                            ),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (!isCurrent) {
                          _updateTicketStatus(ticketId, key);
                        }
                      },
                    ),
                  );
                }),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _getStatusColor(String status, {bool isDark = false}) {
    switch (status.toUpperCase()) {
      case 'OPEN':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);
      case 'IN_PROGRESS':
      case 'IN PROGRESS':
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
      case 'RESOLVED':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF48CEA4);
      case 'CLOSED':
      case 'DONE':
        return isDark ? const Color(0xFF94ABA4) : const Color(0xFF64748B);
      default:
        return Colors.grey;
    }
  }

  List<Map<String, dynamic>> get _filteredTickets {
    if (_selectedFilter == 'ALL') return _tickets;
    if (_selectedFilter == 'IN_PROGRESS') {
      return _tickets
          .where(
            (t) =>
                t['status'] == 'IN_PROGRESS' || t['status'] == 'IN PROGRESS',
          )
          .toList();
    }
    if (_selectedFilter == 'RESOLVED') {
      return _tickets
          .where(
            (t) =>
                t['status'] == 'RESOLVED' ||
                t['status'] == 'DONE' ||
                t['status'] == 'CLOSED',
          )
          .toList();
    }
    return _tickets.where((t) => t['status'] == _selectedFilter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final int openCount = _tickets.where((t) => t['status'] == 'OPEN').length;
    final int inProgressCount = _tickets
        .where(
          (t) => t['status'] == 'IN_PROGRESS' || t['status'] == 'IN PROGRESS',
        )
        .length;
    final int resolvedCount =
        _tickets.where((t) => t['status'] == 'RESOLVED').length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'technician_dashboard_title'.tr(),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Theme.of(context).cardColor,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              Icons.inventory_2_outlined,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            tooltip: 'manage_assets_title'.tr(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ManageAssetsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.menu_book_outlined,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            tooltip: 'Basis Pengetahuan',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const KnowledgeBaseScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.campaign_outlined,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            tooltip: 'Pengumuman',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AnnouncementsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF48CEA4)),
            tooltip: 'Segarkan Tiket',
            onPressed: _fetchTickets,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Color(0xFFE11D48)),
            tooltip: 'Keluar',
            onPressed: () => _logout(context),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF48CEA4),
          onRefresh: _fetchTickets,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Ringkas
                _buildHeaderBanner(),
                const SizedBox(height: 16),

                // Kartu Statistik / Ringkasan Tiket Masuk
                _buildStatsGrid(
                  total: _tickets.length,
                  open: openCount,
                  inProgress: inProgressCount,
                  resolved: resolvedCount,
                ),
                const SizedBox(height: 24),

                // Filter Tabs
                _buildFilterChips(),
                const SizedBox(height: 16),

                // Daftar Tiket
                _buildTicketsList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBanner() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? null : Theme.of(context).cardColor,
        gradient: isDark
            ? const LinearGradient(
                colors: [Color(0xFF164A3A), Color(0xFF0F2E25)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: isDark
            ? Border.all(color: const Color(0xFF20302B), width: 1)
            : null,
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
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1B2E28)
                  : const Color(0xFF48CEA4).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.engineering_rounded,
              color: isDark ? const Color(0xFF34D399) : const Color(0xFF48CEA4),
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halo, $_userName 👋',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'tech_greeting_subtitle'.tr(),
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.8)
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid({
    required int total,
    required int open,
    required int inProgress,
    required int resolved,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildStatItem(
            label: 'summary_total'.tr(),
            count: total,
            color: Theme.of(context).colorScheme.onSurface,
            icon: Icons.confirmation_number_outlined,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatItem(
            label: 'summary_open'.tr(),
            count: open,
            color: const Color(0xFF3B82F6),
            icon: Icons.fiber_new,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatItem(
            label: 'summary_in_progress'.tr(),
            count: inProgress,
            color: const Color(0xFFF59E0B),
            icon: Icons.autorenew,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatItem(
            label: 'summary_resolved'.tr(),
            count: resolved,
            color: const Color(0xFF48CEA4),
            icon: Icons.check_circle_outline,
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem({
    required String label,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'ALL', 'label': 'filter_all'.tr()},
      {'key': 'OPEN', 'label': 'filter_open'.tr()},
      {'key': 'IN_PROGRESS', 'label': 'filter_in_progress'.tr()},
      {'key': 'RESOLVED', 'label': 'filter_resolved'.tr()},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f['key'];
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(
                f['label']!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected
                      ? Colors.white
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              selected: isSelected,
              selectedColor: const Color(0xFF48CEA4),
              backgroundColor: Theme.of(context).cardColor,
              elevation: isSelected ? 1 : 0,
              pressElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected
                      ? const Color(0xFF48CEA4)
                      : Theme.of(context).colorScheme.outline,
                ),
              ),
              onSelected: (_) {
                setState(() {
                  _selectedFilter = f['key']!;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTicketsList() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: CircularProgressIndicator(color: Color(0xFF48CEA4)),
        ),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 44, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.redAccent),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF48CEA4),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _fetchTickets,
              child: Text('try_again'.tr()),
            ),
          ],
        ),
      );
    }

    final filtered = _filteredTickets;

    if (filtered.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada tiket masuk',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedFilter == 'ALL'
                  ? 'Saat ini belum ada tiket keluhan yang dilaporkan.'
                  : 'Tidak ada tiket dengan status $_selectedFilter.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final ticket = filtered[index];
        return _buildTicketCard(ticket);
      },
    );
  }

  Widget _buildTicketCard(Map<String, dynamic> ticket) {
    final String id = ticket['id'] ?? '-';
    final String customer = ticket['customerName'] ?? 'Pelanggan';
    final String description = ticket['description'] ?? '-';
    final String category = ticket['category'] ?? 'Umum';
    final String status = ticket['status'] ?? 'OPEN';
    final String date = ticket['formattedDate'] ?? '-';
    final dynamic rawRating = ticket['rating'];
    final int? rating = (rawRating is num)
        ? rawRating.toInt()
        : int.tryParse(rawRating?.toString() ?? '');
    final String? feedback = ticket['feedback']?.toString();

    final bool isResolved = status.toUpperCase() == 'RESOLVED' ||
        status.toUpperCase() == 'DONE';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color statusColor = _getStatusColor(status, isDark: isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: isDark
            ? Border.all(color: const Color(0xFF20302B), width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            // Aksi klik kartu untuk melihat detail tiket
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TicketDetailScreen(
                  ticketId: id,
                  problem: description,
                  status: status,
                  createdAt: date,
                  ticketData: ticket,
                ),
              ),
            );
            if (mounted) {
              _fetchTickets();
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Kartu: Ticket ID & Badge Status
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.tag,
                          size: 16,
                          color: Color(0xFF48CEA4),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          id,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(
                          alpha: isDark ? 0.15 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: statusColor.withValues(
                            alpha: isDark ? 0.35 : 0.3,
                          ),
                        ),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),

                // Rating & Feedback Pelanggan (khusus tiket RESOLVED)
                if (isResolved &&
                    ((rating != null && rating > 0) ||
                        (feedback != null && feedback.trim().isNotEmpty))) ...[
                  const SizedBox(height: 8),
                  if (rating != null && rating > 0)
                    Row(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(5, (starIdx) {
                            final isFilled = starIdx < rating;
                            return Icon(
                              isFilled ? Icons.star : Icons.star_border,
                              size: 16,
                              color: isFilled
                                  ? const Color(0xFFFFB800) // Oranye/emas
                                  : Theme.of(context).colorScheme.outline,
                            );
                          }),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '($rating.0)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  if (feedback != null && feedback.trim().isNotEmpty) ...[
                    if (rating != null && rating > 0) const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.format_quote_rounded,
                            size: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '"${feedback.trim()}"',
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 10),

                // Nama Pelapor
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      size: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      customer,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Deskripsi Masalah
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: Theme.of(context).dividerColor),
                const SizedBox(height: 10),

                // Footer Kartu: Kategori, Tanggal, dan Tombol Ubah Status
                Row(
                  children: [
                    // Badge Kategori
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.category_outlined,
                            size: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            category,
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Tanggal Laporan
                    Expanded(
                      child: Text(
                        date,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Tombol Chat
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(
                          color: Color(0xFF3B82F6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(
                        Icons.chat_bubble_outline,
                        size: 16,
                        color: Color(0xFF3B82F6),
                      ),
                      label: Text(
                        'btn_chat'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3B82F6),
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TicketChatScreen(
                              ticketId: id,
                              ticketCode: id,
                              ticketTitle: description,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),

                    // Tombol Aksi Ubah Status
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(
                          color: Color(0xFF48CEA4),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(
                        Icons.edit_note,
                        size: 16,
                        color: Color(0xFF48CEA4),
                      ),
                      label: Text(
                        'btn_change_status'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF48CEA4),
                        ),
                      ),
                      onPressed: () {
                        _showUpdateStatusSheet(context, ticket);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
