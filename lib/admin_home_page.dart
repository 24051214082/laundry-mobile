import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_bottom_nav.dart';
import 'user_profile_store.dart';
import 'user_session.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final _supabase = Supabase.instance.client;
  Timer? _refreshTimer;

  bool _isLoading = true;
  int _waitingCount = 0;
  int _processCount = 0;
  int _doneCount = 0;
  var _recentOrders = [];

  static const Color _navy = Color(0xFF1B4E6C);
  static const Color _teal = Color(0xFF338CA8);
  static const Color _bg = Color(0xFFD8F1FD);

  @override
  void initState() {
    super.initState();
    _loadDashboardData(showLoader: true);
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) _loadDashboardData(showLoader: false);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboardData({bool showLoader = false}) async {
    if (showLoader && mounted) setState(() => _isLoading = true);
    try {
      final userNameById = {};
      final userAvatarById = {};
      final userAvatarByName = {};

      try {
        final usersRes = await _supabase
            .from('users')
            .select('id, name, email, avatar_url');
        for (final row in usersRes) {
          final u = Map.from(row as Map);
          final uid = (u['id'] ?? '').toString().trim();
          if (uid.isEmpty) continue;
          final rawName = (u['name'] ?? '').toString().trim();
          final avatar = (u['avatar_url'] ?? '').toString().trim();

          if (rawName.isNotEmpty) {
            userNameById[uid] = rawName;
            if (avatar.isNotEmpty) {
              userAvatarByName[rawName.toLowerCase()] = avatar;
            }
          }
          if (avatar.isNotEmpty) {
            userAvatarById[uid] = avatar;
          }
        }
      } catch (_) {}

      final ordersRes = await _supabase
          .from('orders')
          .select()
          .order('created_at', ascending: false);

      int waiting = 0;
      int process = 0;
      int done = 0;
      final parsedOrders = [];

      for (final raw in ordersRes) {
        final row = Map.from(raw as Map);
        final statusRaw = (row['status'] ?? 'Menunggu').toString().trim();
        final statusLower = statusRaw.toLowerCase();

        if (statusLower.contains('batal')) {
          continue;
        } else if (statusLower.contains('selesai') ||
            statusLower.contains('diambil')) {
          done++;
        } else if (statusLower.contains('proses') ||
            statusLower.contains('cuci') ||
            statusLower.contains('setrika') ||
            statusLower.contains('penyetrikaan') ||
            statusLower.contains('pengeringan') ||
            statusLower.contains('antar')) {
          process++;
        } else {
          waiting++;
        }

        final uid = (row['user_id'] ?? '').toString().trim();
        String customerName = (row['customer_name'] ?? '').toString().trim();
        if ((customerName.isEmpty ||
                customerName.toLowerCase() == 'pelanggan') &&
            uid.isNotEmpty &&
            userNameById[uid] != null) {
          customerName = userNameById[uid].toString();
        }
        if (customerName.isEmpty) customerName = 'Pelanggan';

        final avatarUrl = (uid.isNotEmpty && userAvatarById[uid] != null)
            ? userAvatarById[uid].toString()
            : (userAvatarByName[customerName.toLowerCase()] ?? '').toString();

        row['_resolvedName'] = customerName;
        row['_resolvedAvatar'] = avatarUrl;
        parsedOrders.add(row);
      }

      if (!mounted) return;
      setState(() {
        _waitingCount = waiting;
        _processCount = process;
        _doneCount = done;
        _recentOrders = parsedOrders.take(4).toList();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (showLoader) setState(() => _isLoading = false);
    }
  }

  String _formatDateLabel(dynamic rawCreatedAt) {
    if (rawCreatedAt == null) return '';
    final dt = DateTime.tryParse(rawCreatedAt.toString())?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Hari ini • ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  Map<String, Color> _statusStyle(String status) {
    final lower = status.toLowerCase();
    if (lower.contains('selesai') || lower.contains('diambil')) {
      return {
        'fg': const Color(0xFF15803D),
        'bg': const Color(0xFFDCFCE7),
      };
    }
    if (lower.contains('proses') ||
        lower.contains('cuci') ||
        lower.contains('setrika') ||
        lower.contains('antar')) {
      return {
        'fg': const Color(0xFFB45309),
        'bg': const Color(0xFFFEF3C7),
      };
    }
    return {
      'fg': const Color(0xFF0369A1),
      'bg': const Color(0xFFE0F2FE),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadDashboardData(showLoader: false),
          color: _navy,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 18),
                _buildSummaryCard(context),
                const SizedBox(height: 22),
                _sectionTitle('Menu Utama'),
                const SizedBox(height: 12),
                _buildMenuGrid(context),
                const SizedBox(height: 24),
                _buildRecentOrdersHeader(context),
                const SizedBox(height: 12),
                _buildRecentOrdersSection(context),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const AdminBottomNav(currentIndex: 0),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final adminName = (UserSession.name != null && UserSession.name!.isNotEmpty)
        ? UserSession.name!
        : 'Admin';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Halo,',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF2C6B8E),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF16A34A),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Outlet Aktif',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                adminName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Pantau ringkasan pesanan & operasional laundry hari ini',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF326D8C),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, '/admin-notification'),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: _navy,
                  size: 22,
                ),
              ),
              if (_waitingCount > 0)
                Positioned(
                  top: 2,
                  right: 2,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Tooltip(
          message: 'Profil Admin',
          child: GestureDetector(
            onTap: () =>
                Navigator.pushReplacementNamed(context, '/admin-profile'),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1F3A6E), Color(0xFF338CA8)],
                ),
                border: Border.all(color: Colors.white, width: 2.2),
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.16),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                color: Colors.white,
                size: 23,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final totalActive = _waitingCount + _processCount + _doneCount;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.analytics_rounded,
                      size: 17,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Ringkasan Pesanan',
                    style: GoogleFonts.poppins(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isLoading ? 'Memuat...' : 'Total $totalActive Pesanan',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _summaryItem(
                context: context,
                title: 'Menunggu',
                count: _isLoading ? '-' : '$_waitingCount',
                icon: Icons.hourglass_top_rounded,
                color: const Color(0xFF0284C7),
                bg: const Color(0xFFE0F2FE),
              ),
              _divider(),
              _summaryItem(
                context: context,
                title: 'Diproses',
                count: _isLoading ? '-' : '$_processCount',
                icon: Icons.local_laundry_service_rounded,
                color: const Color(0xFFD97706),
                bg: const Color(0xFFFEF3C7),
              ),
              _divider(),
              _summaryItem(
                context: context,
                title: 'Selesai',
                count: _isLoading ? '-' : '$_doneCount',
                icon: Icons.check_circle_rounded,
                color: const Color(0xFF16A34A),
                bg: const Color(0xFFDCFCE7),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        height: 58,
        width: 1,
        color: const Color(0xFFE2E8F0),
      );

  Widget _summaryItem({
    required BuildContext context,
    required String title,
    required String count,
    required IconData icon,
    required Color color,
    required Color bg,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/manage-orders'),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(height: 8),
              Text(
                count,
                style: GoogleFonts.poppins(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isWide ? 4 : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 128,
          ),
          children: [
            _menuCard(
              title: 'Manajemen Pesanan',
              subtitle: 'Konfirmasi & update status',
              icon: Icons.local_laundry_service_outlined,
              color: const Color(0xFF3B82F6),
              onTap: () async {
                await Navigator.pushNamed(context, '/manage-orders');
                if (mounted) _loadDashboardData(showLoader: false);
              },
            ),
            _menuCard(
              title: 'Rekap Transaksi',
              subtitle: 'Pantau pendapatan harian',
              icon: Icons.bar_chart_rounded,
              color: const Color(0xFF16A34A),
              onTap: () =>
                  Navigator.pushNamed(context, '/rekapitulasi-transaksi'),
            ),
            _menuCard(
              title: 'Data Customer',
              subtitle: 'Informasi kontak pelanggan',
              icon: Icons.people_alt_rounded,
              color: const Color(0xFF8B5CF6),
              onTap: () => Navigator.pushNamed(context, '/customer-data'),
            ),
            _menuCard(
              title: 'Kelola Layanan',
              subtitle: 'Atur tarif & paket laundry',
              icon: Icons.dry_cleaning_rounded,
              color: const Color(0xFFF59E0B),
              onTap: () => Navigator.pushNamed(context, '/manage-services'),
            ),
          ],
        );
      },
    );
  }

  Widget _menuCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDecoration(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 23),
              ),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 11, color: color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentOrdersHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            _sectionTitle('Pesanan Masuk Terbaru'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Live',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _teal,
                ),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: () async {
            await Navigator.pushNamed(context, '/manage-orders');
            if (mounted) _loadDashboardData(showLoader: false);
          },
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(
            Icons.arrow_forward_rounded,
            size: 15,
            color: Color(0xFF0284C7),
          ),
          label: Text(
            'Lihat Semua',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF0284C7),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentOrdersSection(BuildContext context) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: _cardDecoration(radius: 18),
        child: const Center(
          child: CircularProgressIndicator(color: _navy),
        ),
      );
    }

    if (_recentOrders.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: _cardDecoration(radius: 18),
        child: Column(
          children: [
            const Icon(
              Icons.inbox_rounded,
              size: 32,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 8),
            Text(
              'Belum ada pesanan masuk',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF475569),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _recentOrders.map((raw) {
        final order = Map.from(raw as Map);
        final rawCode = (order['order_code'] ?? '-').toString().trim();
        final code = rawCode.startsWith('#') ? rawCode : '#$rawCode';
        final name = (order['_resolvedName'] ?? 'Pelanggan').toString();
        final avatarUrl = (order['_resolvedAvatar'] ?? '').toString();
        final serviceName = (order['service_name'] ?? 'Laundry').toString();
        final qty = (order['weight_or_qty'] ?? '').toString().trim();
        final speed = (order['speed'] ?? '').toString().trim();
        final status = (order['status'] ?? 'Menunggu').toString();
        final timeLabel = _formatDateLabel(order['created_at']);

        final detailParts = <String>[
          serviceName,
          if (qty.isNotEmpty) qty,
          if (speed.isNotEmpty) speed,
        ];

        final colors = _statusStyle(status);

        return _buildOrderItem(
          context: context,
          code: code,
          name: name,
          avatarUrl: avatarUrl,
          service: detailParts.join(' • '),
          timeLabel: timeLabel,
          status: status,
          statusColor: colors['fg']!,
          statusBg: colors['bg']!,
        );
      }).toList(),
    );
  }

  Widget _buildOrderItem({
    required BuildContext context,
    required String code,
    required String name,
    required String avatarUrl,
    required String service,
    required String timeLabel,
    required String status,
    required Color statusColor,
    required Color statusBg,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () async {
            await Navigator.pushNamed(context, '/manage-orders');
            if (mounted) _loadDashboardData(showLoader: false);
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: _cardDecoration(radius: 18),
            child: Row(
              children: [
                UserAvatarWidget(
                  avatarUrl: avatarUrl,
                  fallbackName: name,
                  size: 44,
                ),
                const SizedBox(width: 12),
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
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: _navy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              code,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0369A1),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        service,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: const Color(0xFF475569),
                        ),
                      ),
                      if (timeLabel.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          timeLabel,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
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

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: _navy,
      ),
    );
  }

  BoxDecoration _cardDecoration({required double radius}) {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: const Color(0xFFE2E8F0).withValues(alpha: 0.7),
      ),
      boxShadow: [
        BoxShadow(
          color: _navy.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}