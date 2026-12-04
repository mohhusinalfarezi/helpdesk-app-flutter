import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/rating_dialog.dart';
import 'package:helpdesk_app/config/api_config.dart';

class TicketDetailScreen extends StatefulWidget {
  final String ticketId;
  final String problem;
  final String status;
  final String createdAt;
  final dynamic ticketData;
  final String? technicianName;

  const TicketDetailScreen({
    super.key,
    required this.ticketId,
    required this.problem,
    required this.status,
    required this.createdAt,
    this.ticketData,
    this.technicianName,
  });

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late String _problem;
  late String _status;
  late String _createdAt;
  bool _isRefreshing = false;
  dynamic _ticketData;
  String? _technicianName;
  int? _rating;
  String? _feedback;

  // State Diskusi & Balasan Teknisi
  List<Map<String, dynamic>> _messages = [];
  bool _isLoadingMessages = true;
  bool _isSendingMessage = false;
  String _messagesError = '';

  @override
  void initState() {
    super.initState();
    _status = widget.status;
    _createdAt = widget.createdAt;
    _technicianName = widget.technicianName;
    if (widget.ticketData != null) {
      _ticketData = widget.ticketData;
      _technicianName ??= _extractTechnicianName(_ticketData);
      final initialDesc = _extractTicketDescription(_ticketData);
      _problem = initialDesc.isNotEmpty ? initialDesc : widget.problem;
    } else {
      _problem = widget.problem;
    }
    _refreshAll();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<String> _getCleanToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token') ?? '';
    if (token.startsWith('Bearer ')) {
      return token.substring(7).trim();
    }
    return token.trim();
  }

  String _extractTicketDescription(dynamic data) {
    if (data is Map) {
      final desc = data['description']?.toString().trim();
      if (desc != null && desc.isNotEmpty) return desc;
      final prob = data['problem']?.toString().trim();
      if (prob != null && prob.isNotEmpty) return prob;
    }
    return '';
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _fetchTicketDetails(),
      _fetchMessages(),
    ]);
  }

  String? _extractTechnicianName(dynamic data) {
    if (data == null) return null;
    if (data is Map) {
      final name = data['technicianName'] ??
          data['technician_name'] ??
          data['assignedTechnician'] ??
          (data['technician'] is Map
              ? (data['technician']['technicianName'] ??
                  data['technician']['name'])
              : null);
      if (name != null && name.toString().trim().isNotEmpty) {
        return name.toString().trim();
      }
    }
    return null;
  }

  Future<void> _fetchTicketDetails() async {
    if (!mounted) return;
    setState(() {
      _isRefreshing = true;
    });

    try {
      final token = await _getCleanToken();

      if (token.isNotEmpty) {
        dynamic matched;

        // 1. Coba ambil dari endpoint detail spesifik /api/tickets/{ticketId}
        try {
          final detailRes = await http.get(
            Uri.parse('${ApiConfig.baseUrl}/api/tickets/${widget.ticketId}'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          );
          if (detailRes.statusCode == 200) {
            final decoded = json.decode(detailRes.body);
            if (decoded is Map) {
              if (decoded['data'] is Map) {
                matched = decoded['data'];
              } else if (decoded['ticket'] is Map) {
                matched = decoded['ticket'];
              } else {
                matched = decoded;
              }
            }
          }
        } catch (_) {}

        // 2. Fallback ke /my-tickets jika belum didapat
        if (matched == null) {
          try {
            final response = await http.get(
              Uri.parse('${ApiConfig.baseUrl}/api/tickets/my-tickets'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
            );
            if (response.statusCode == 200) {
              final decoded = json.decode(response.body);
              final List<dynamic> data = decoded is List
                  ? decoded
                  : (decoded is Map && decoded['data'] is List
                      ? decoded['data']
                      : []);
              matched = data.firstWhere(
                (t) =>
                    t['ticketId']?.toString() == widget.ticketId ||
                    t['id']?.toString() == widget.ticketId,
                orElse: () => null,
              );
            }
          } catch (_) {}
        }

        // 3. Fallback ke /all jika user adalah teknisi/admin
        if (matched == null) {
          try {
            final allRes = await http.get(
              Uri.parse('${ApiConfig.baseUrl}/api/tickets/all'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
            );
            if (allRes.statusCode == 200) {
              final decoded = json.decode(allRes.body);
              final List<dynamic> allData = decoded is List
                  ? decoded
                  : (decoded is Map && decoded['data'] is List
                      ? decoded['data']
                      : []);
              matched = allData.firstWhere(
                (t) =>
                    t['ticketId']?.toString() == widget.ticketId ||
                    t['id']?.toString() == widget.ticketId,
                orElse: () => null,
              );
            }
          } catch (_) {}
        }

        if (matched != null && mounted) {
          final String newStatus = (matched['currentStatus']?.toString() ??
                  matched['status']?.toString() ??
                  _status)
              .trim()
              .toUpperCase();

          final String extractedDesc = _extractTicketDescription(matched);
          final String newProblem =
              extractedDesc.isNotEmpty ? extractedDesc : _problem;

          final dynamic rawDate = matched['reportDate'] ??
              matched['createdAt'] ??
              matched['created_at'] ??
              matched['report_date'] ??
              matched['date'] ??
              matched['timestamp'];

          String newDate = '';
          if (rawDate != null && rawDate.toString().trim().isNotEmpty) {
            final dateStr = rawDate.toString().trim();
            try {
              final dt = DateTime.parse(dateStr).toLocal();
              newDate =
                  '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
            } catch (_) {
              newDate = dateStr;
            }
          }

          final dynamic rawRating = matched['rating'];
          final int? newRating = (rawRating is num)
              ? rawRating.toInt()
              : int.tryParse(rawRating?.toString() ?? '');
          final String? newFeedback = matched['feedback']?.toString();
          final String? fetchedTech = _extractTechnicianName(matched);

          setState(() {
            _status = newStatus;
            _problem = newProblem;
            _ticketData = matched;
            _rating = newRating;
            _feedback = newFeedback;
            if (fetchedTech != null && fetchedTech.isNotEmpty) {
              _technicianName = fetchedTech;
            }
            if (newDate.isNotEmpty) {
              _createdAt = newDate;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching ticket detail: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _fetchMessages() async {
    if (!mounted) return;
    setState(() {
      _isLoadingMessages = _messages.isEmpty;
      _messagesError = '';
    });

    try {
      final token = await _getCleanToken();
      if (token.isEmpty) {
        if (mounted) {
          setState(() {
            _messagesError = 'Sesi login tidak valid. Silakan login ulang.';
            _isLoadingMessages = false;
          });
        }
        return;
      }

      final response = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/tickets/${widget.ticketId}/messages',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final dynamic rawData = jsonDecode(response.body);
        List<dynamic> list = [];
        if (rawData is List) {
          list = rawData;
        } else if (rawData is Map && rawData['data'] is List) {
          list = rawData['data'];
        } else if (rawData is Map && rawData['messages'] is List) {
          list = rawData['messages'];
        }

        final parsed = list.map<Map<String, dynamic>>((m) {
          final sender = m is Map && m['sender'] is Map ? m['sender'] : null;
          return {
            'id': m['id']?.toString() ?? '',
            'message': m['message']?.toString() ??
                m['content']?.toString() ??
                m['text']?.toString() ??
                '',
            'senderName': m['senderName']?.toString() ??
                m['sender_name']?.toString() ??
                sender?['name']?.toString() ??
                sender?['fullName']?.toString() ??
                sender?['username']?.toString() ??
                'Pengguna',
            'senderRole': m['senderRole']?.toString() ??
                m['sender_role']?.toString() ??
                sender?['role']?.toString() ??
                '',
            'createdAt': m['createdAt']?.toString() ??
                m['created_at']?.toString() ??
                m['timestamp']?.toString() ??
                '',
          };
        }).toList();

        if (mounted) {
          setState(() {
            _messages = parsed;
            _isLoadingMessages = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _messagesError =
                'Gagal memuat diskusi (HTTP ${response.statusCode})';
            _isLoadingMessages = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messagesError = 'Gagal terhubung ke server: $e';
          _isLoadingMessages = false;
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSendingMessage) return;

    setState(() => _isSendingMessage = true);

    try {
      final token = await _getCleanToken();
      if (token.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sesi login tidak valid. Silakan login ulang.'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }

      final response = await http.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/tickets/${widget.ticketId}/messages',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'message': text}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        _messageController.clear();
        await _fetchMessages();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal mengirim pesan (HTTP ${response.statusCode})',
              ),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kesalahan jaringan: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSendingMessage = false);
      }
    }
  }

  bool _isTechnicianMessage(Map<String, dynamic> msg) {
    final role = (msg['senderRole'] ?? '').toString().trim().toUpperCase();
    if (role.isNotEmpty) {
      return role.contains('TECH') ||
          role.contains('TEKNISI') ||
          role.contains('ADMIN') ||
          role.contains('STAFF') ||
          role.contains('SUPPORT');
    }
    final senderName =
        (msg['senderName'] ?? '').toString().trim().toLowerCase();
    final techName = (_technicianName ?? '').trim().toLowerCase();
    if (techName.isNotEmpty && senderName == techName) {
      return true;
    }
    return false;
  }

  String _formatMessageTime(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return '';
    try {
      final dt = DateTime.parse(rawDate.trim()).toLocal();
      final now = DateTime.now();
      final timeStr =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
        return timeStr;
      }
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} $timeStr';
    } catch (_) {
      return rawDate;
    }
  }

  Color _getStatusColor(bool isDark) {
    switch (_status.toUpperCase()) {
      case 'OPEN':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);
      case 'IN_PROGRESS':
      case 'IN PROGRESS':
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B);
      case 'RESOLVED':
      case 'CLOSED':
      case 'DONE':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF48CEA4);
      default:
        return isDark ? const Color(0xFF94ABA4) : Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = _getStatusColor(isDark);
    final isResolved = _status.toUpperCase() == 'RESOLVED' ||
        _status.toUpperCase() == 'CLOSED' ||
        _status.toUpperCase() == 'DONE';

    final String? techName =
        _technicianName ?? _extractTechnicianName(_ticketData);
    final bool hasTechnician = techName != null && techName.trim().isNotEmpty;
    final String badgeText =
        hasTechnician ? techName.trim() : 'waiting_technician'.tr();
    final IconData badgeIcon = hasTechnician
        ? Icons.engineering_outlined
        : Icons.hourglass_empty_rounded;
    final Color badgeBg = isDark
        ? Theme.of(context).cardColor
        : (hasTechnician ? const Color(0xFFE6F7F2) : const Color(0xFFFFF4ED));
    final Color badgeTextColor = hasTechnician
        ? (isDark ? const Color(0xFF48CEA4) : const Color(0xFF0F766E))
        : (isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C));

    String displayDate = _createdAt.trim();
    if (displayDate.isEmpty || displayDate == 'Tanggal tidak tersedia') {
      final now = DateTime.now();
      displayDate =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              color: const Color(0xFF48CEA4),
              onRefresh: _refreshAll,
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
              // HEADER DENGAN TEMA HIJAU OVERLAP
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // Background Header Hijau
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(
                      top: 60,
                      bottom: 80,
                      left: 24,
                      right: 24,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? const [Color(0xFF164A3A), Color(0xFF0F2E25)]
                            : const [Color(0xFF48CEA4), Color(0xFF38B28B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.pop(context, true),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.only(left: 4.0),
                                  child: Icon(
                                    Icons.arrow_back_ios,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: Text(
                                  'ticket_details_title'.tr(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: _isRefreshing ? null : _refreshAll,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: _isRefreshing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.refresh,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 36),
                        Text(
                          '#${widget.ticketId}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            // Status Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? statusColor.withValues(alpha: 0.16)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: isDark
                                    ? Border.all(
                                        color: statusColor.withValues(
                                          alpha: 0.4,
                                        ),
                                        width: 1,
                                      )
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _status.toUpperCase(),
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Teknisi Penanggung Jawab Badge (Informatif)
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      badgeIcon,
                                      color: badgeTextColor,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        badgeText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: badgeTextColor,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // KARTU ISSUE DESCRIPTION (OVERLAPPING)
                  Container(
                    margin: const EdgeInsets.only(top: 220, left: 24, right: 24),
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'issue_description'.tr(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _problem.trim().isEmpty && _isRefreshing
                              ? 'Memuat deskripsi kendala...'
                              : (_problem.trim().isNotEmpty ? _problem : '-'),
                          style: TextStyle(
                            fontSize: 15,
                            color: _problem.trim().isEmpty && _isRefreshing
                                ? Theme.of(context).colorScheme.onSurfaceVariant
                                : Theme.of(context).colorScheme.onSurface,
                            fontStyle: _problem.trim().isEmpty && _isRefreshing
                                ? FontStyle.italic
                                : FontStyle.normal,
                            height: 1.5,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(color: Theme.of(context).dividerColor),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              displayDate,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // TIMELINE STATUS TRACKING
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ticket_progress'.tr(),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 24),
                      _buildTimelineStep(
                        title: 'progress_created'.tr(),
                        subtitle: 'progress_created_desc'.tr(),
                        isActive: true,
                        isLast: false,
                      ),
                      _buildTimelineStep(
                        title: 'progress_in_progress'.tr(),
                        subtitle: 'progress_in_progress_desc'.tr(),
                        isActive: _status.toUpperCase() == 'IN_PROGRESS' ||
                            _status.toUpperCase() == 'IN PROGRESS' ||
                            isResolved,
                        isLast: false,
                      ),
                      _buildTimelineStep(
                        title: 'progress_resolved'.tr(),
                        subtitle: 'progress_resolved_desc'.tr(),
                        isActive: isResolved,
                        isLast: true,
                      ),
                    ],
                  ),
                ),
              ),

              // DISKUSI & BALASAN TEKNISI
              const SizedBox(height: 24),
              _buildDiscussionSection(),

              // RATING & FEEDBACK SECTION JIKA TIKET RESOLVED
              if (isResolved)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Container(
                    margin: const EdgeInsets.only(top: 24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _rating != null && _rating! > 0
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFFD97706),
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'already_reviewed'.tr(),
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: List.generate(5, (starIdx) {
                                      return Icon(
                                        starIdx < _rating!
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        size: 20,
                                        color: const Color(0xFFFFB800),
                                      );
                                    }),
                                  ),
                                ],
                              ),
                              if (_feedback != null &&
                                  _feedback!.trim().isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .outline,
                                    ),
                                  ),
                                  child: Text(
                                    '"$_feedback"',
                                    style: TextStyle(
                                      fontStyle: FontStyle.italic,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'rating_title'.tr(),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'rating_subtitle'.tr(),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    showRatingDialog(
                                      context,
                                      _ticketData ??
                                          {
                                            'id': widget.ticketId,
                                            'ticketId': widget.ticketId,
                                          },
                                      onSuccess: _fetchTicketDetails,
                                    );
                                  },
                                  icon: Icon(
                                    Icons.star_rounded,
                                    size: 20,
                                    color: isDark
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFFD97706),
                                  ),
                                  label: Text(
                                    'give_feedback'.tr(),
                                    style: TextStyle(
                                      color: isDark
                                          ? const Color(0xFFFBBF24)
                                          : const Color(0xFF92400E),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor: isDark
                                        ? const Color(0xFFF59E0B)
                                            .withValues(alpha: 0.2)
                                        : const Color(0xFFFEF3C7),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: isDark
                                            ? const Color(0xFFF59E0B)
                                                .withValues(alpha: 0.4)
                                            : const Color(0xFFFDE68A),
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
          ),
          if (isResolved)
            _buildResolvedChatBanner()
          else
            _buildChatInputBar(),
        ],
      ),
    );
  }

  Widget _buildDiscussionSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.forum_outlined,
                      size: 18,
                      color: Color(0xFF48CEA4),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Diskusi & Balasan Teknisi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _isLoadingMessages ? null : _fetchMessages,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoadingMessages)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Color(0xFF48CEA4),
                    ),
                  ),
                ),
              )
            else if (_messagesError.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFFEF4444).withValues(alpha: 0.4)
                        : const Color(0xFFFECACA),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _messagesError,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFB91C1C),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _fetchMessages,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Coba Lagi'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF48CEA4),
                      ),
                    ),
                  ],
                ),
              )
            else if (_messages.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 32,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada diskusi pada tiket ini.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kirim pesan di bawah untuk berkomunikasi dengan teknisi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _buildChatBubble(_messages[index]);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBubble(Map<String, dynamic> msg) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isTechnician = _isTechnicianMessage(msg);
    final String senderName =
        (msg['senderName']?.toString().trim().isNotEmpty ?? false)
            ? msg['senderName'].toString().trim()
            : (isTechnician ? 'Teknisi' : 'User');
    final String messageText = msg['message']?.toString() ?? '';
    final String timeStr = _formatMessageTime(msg['createdAt']?.toString());

    return Align(
      alignment: isTechnician ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isTechnician
                ? (isDark
                    ? const Color(0xFF48CEA4).withValues(alpha: 0.16)
                    : const Color(0xFFE6F7F2))
                : (isDark
                    ? const Color(0xFF2A2A2A)
                    : const Color(0xFF1E293B)),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isTechnician ? 4 : 16),
              bottomRight: Radius.circular(isTechnician ? 16 : 4),
            ),
            border: isTechnician
                ? Border.all(
                    color: const Color(0xFF48CEA4).withValues(alpha: 0.45),
                  )
                : null,
          ),
          child: Column(
            crossAxisAlignment: isTechnician
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isTechnician) ...[
                    Icon(
                      Icons.engineering_outlined,
                      size: 13,
                      color: isDark
                          ? const Color(0xFF48CEA4)
                          : const Color(0xFF0F766E),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isTechnician
                            ? (isDark
                                ? const Color(0xFF48CEA4)
                                : const Color(0xFF0F766E))
                            : const Color(0xFF48CEA4),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                messageText,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: isTechnician
                      ? Theme.of(context).colorScheme.onSurface
                      : Colors.white,
                ),
              ),
              if (timeStr.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  timeStr,
                  style: TextStyle(
                    fontSize: 10,
                    color: isTechnician
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 4,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: 'Tulis balasan atau pesan...',
                  hintStyle: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF48CEA4),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: _isSendingMessage
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
              onPressed: _isSendingMessage ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResolvedChatBanner() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Masalah telah diselesaikan. Sesi chat ditutup.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineStep({
    required String title,
    required String subtitle,
    required bool isActive,
    required bool isLast,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: isActive
                    ? const Color(0xFF48CEA4)
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
                border: isActive
                    ? Border.all(
                        color: const Color(0xFF48CEA4).withValues(alpha: 0.3),
                        width: 4,
                      )
                    : Border.all(
                        color: Theme.of(context).colorScheme.outline,
                        width: 2,
                      ),
              ),
              child: isActive
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 45,
                color: isActive
                    ? const Color(0xFF48CEA4)
                    : Theme.of(context).colorScheme.outline,
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isActive
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isActive
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
