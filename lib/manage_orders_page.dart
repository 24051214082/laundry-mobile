import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'order_confirmation_page.dart';

class ManageOrdersPage extends StatefulWidget {
  const ManageOrdersPage({super.key});

  @override
  State<ManageOrdersPage> createState() => _ManageOrdersPageState();
}

class AdminOrderModel {
  final String dbId;
  final String? userId;
  final String id;
  final String customerName;
  final String orderDate;
  final DateTime? createdAt;
  final String pickupMethod;
  final String deliveryMethod;
  String rawServiceName;
  int weightOrQty;
  final OrderSummary summary;
  String status;
  String finalPrice;
  int numericPrice;
  bool isPriceLocked;


  AdminOrderModel({
    required this.dbId,
    this.userId,
    required this.id,
    required this.customerName,
    required this.orderDate,
    this.createdAt,
    required this.pickupMethod,
    required this.deliveryMethod,
    required this.rawServiceName,
    required this.weightOrQty,
    required this.summary,
    required this.status,
    required this.finalPrice,
    required this.numericPrice,
    this.isPriceLocked = false,
  });

  factory AdminOrderModel.fromMap(
    Map<String, dynamic> map, {
    int defaultMinWeightKiloan = 7,
  }) {
    final String orderCode = (map['order_code'] ?? '-').toString();
    final String custName = (map['customer_name'] ?? 'Pelanggan').toString();
    final String serviceName = (map['service_name'] ?? 'Laundry').toString();
    final String speed = (map['speed'] ?? 'Reguler').toString();
    final String treatment = (map['treatment'] ?? 'Cuci Saja').toString();
    final String detergent =
        (map['detergent_name'] ?? 'Standar / Bawa Sendiri').toString();
    final String perfume =
        (map['perfume_name'] ?? 'Standar / Bawa Sendiri').toString();
    final String pickup = (map['pickup_method'] ?? 'Penjemputan').toString();
    final String delivery =
        (map['delivery_method'] ?? 'Diantar Kurir').toString();
    final String schedule = (map['pickup_schedule'] ?? '-').toString();
    final String address = (map['address'] ?? '-').toString();

    final bool isKiloan = serviceName.toLowerCase().contains('kiloan');
    final int fallbackQty = isKiloan ? defaultMinWeightKiloan : 1;
    final int parsedWeight = (map['weight_or_qty'] is num)
        ? (map['weight_or_qty'] as num).round()
        : int.tryParse((map['weight_or_qty'] ?? '$fallbackQty').toString()) ??
            fallbackQty;

    final String defaultStatus = pickup.toLowerCase().contains('antar sendiri')
        ? 'Pesanan Masuk'
        : 'Penjemputan';
    final String status = (map['status'] ?? defaultStatus).toString().trim();

    final int totalInt = (map['total_price'] is num)
        ? (map['total_price'] as num).toInt()
        : int.tryParse((map['total_price'] ?? '0').toString()) ?? 0;

    final String formattedPrice = _formatRupiah(totalInt);

    String formattedDate = '-';
    DateTime? parsedCreatedAt;
    if (map['created_at'] != null) {
      final dt = DateTime.tryParse(map['created_at'].toString())?.toLocal();
      if (dt != null) {
        parsedCreatedAt = dt;
        const months = [
          'Januari',
          'Februari',
          'Maret',
          'April',
          'Mei',
          'Juni',
          'Juli',
          'Agustus',
          'September',
          'Oktober',
          'November',
          'Desember'
        ];
        final hour = dt.hour.toString().padLeft(2, '0');
        final minute = dt.minute.toString().padLeft(2, '0');
        formattedDate =
            '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute WIB';
      }
    }

    final int effectiveQty =
        isKiloan ? parsedWeight : (parsedWeight > 0 ? parsedWeight : 1);
    final bool locked = status != 'Penjemputan' &&
        status != 'Pesanan Masuk' &&
        status != 'Konfirmasi Harga' &&
        totalInt > 0;

    final String unitLabel = isKiloan ? '$effectiveQty kg' : '$effectiveQty pcs';

    return AdminOrderModel(
      dbId: map['id'].toString(),
      userId: map['user_id']?.toString(),
      id: orderCode,
      customerName: custName,
      orderDate: formattedDate,
      createdAt: parsedCreatedAt,
      pickupMethod: pickup,
      deliveryMethod: delivery,
      rawServiceName: serviceName,
      weightOrQty: effectiveQty,
      status: status,
      finalPrice: formattedPrice,
      numericPrice: totalInt,
      isPriceLocked: locked,
      summary: OrderSummary(
        jenisLaundry: '$serviceName ($unitLabel)',
        kecepatan: speed,
        pengerjaan: treatment,
        deterjen: detergent,
        pewangi: perfume,
        metode: 'Jemput: $pickup • Kirim: $delivery',
        jadwal: schedule,
        alamat: address,
        weightOrQty: effectiveQty,
        estimatedTotal: totalInt,
        biaya: [
          CostItem('Layanan ($serviceName)', formattedPrice),
          CostItem('Berat / Jumlah', unitLabel),
        ],
        subtotal: formattedPrice,
      ),
    );
  }

  static String _formatRupiah(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }
    return 'Rp${buffer.toString().split('').reversed.join()}';
  }
}

class _ManageOrdersPageState extends State<ManageOrdersPage> {
  final _supabase = Supabase.instance.client;

  // Atur durasi highlight kartu dan snackbar secara terpisah sesuai kebutuhan
  static const Duration _highlightDuration = Duration(milliseconds: 2500);
  static const Duration _snackBarDuration = Duration(milliseconds: 2500);

  late final TextStyle _appBarTitleStyle = GoogleFonts.poppins(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _searchHintStyle = GoogleFonts.poppins(
    fontSize: 12.5,
    color: Colors.grey.shade500,
  );
  late final TextStyle _searchInputStyle = GoogleFonts.poppins(
    fontSize: 13,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _chipSelectedStyle = GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
  late final TextStyle _chipUnselectedStyle = GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _emptyStateStyle = GoogleFonts.poppins(
    fontSize: 13,
    color: const Color(0xFF64748B),
  );
  late final TextStyle _cardIdStyle = GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _cardDateStyle = GoogleFonts.poppins(
    fontSize: 10.5,
    color: Colors.grey.shade600,
  );
  late final TextStyle _cardStatusDoneStyle = GoogleFonts.poppins(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF15803D),
  );
  late final TextStyle _cardStatusCancelStyle = GoogleFonts.poppins(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: const Color(0xFFB91C1C),
  );
  late final TextStyle _cardStatusDefaultStyle = GoogleFonts.poppins(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _cardServiceStyle = GoogleFonts.poppins(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _cardCustomerStyle = GoogleFonts.poppins(
    fontSize: 11.5,
    color: Colors.grey.shade600,
  );
  late final TextStyle _cardPriceLabelStyle = GoogleFonts.poppins(
    fontSize: 10,
    color: Colors.grey.shade600,
  );
  late final TextStyle _cardPriceValueStyle = GoogleFonts.poppins(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: const Color(0xFF1F3A6E),
  );
  late final TextStyle _cardDetailBtnStyle = GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF334155),
  );
  late final TextStyle _cardLockPriceStyle = GoogleFonts.poppins(
    fontSize: 10,
    color: const Color(0xFF263F73),
  );
  late final TextStyle _cardActionBtnStyle = GoogleFonts.poppins(
    fontSize: 11,
    color: Colors.white,
    fontWeight: FontWeight.w600,
  );
  late final TextStyle _cardBadgeDoneStyle = GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: Colors.green.shade800,
  );
  late final TextStyle _cardBadgeCancelStyle = GoogleFonts.poppins(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: Colors.red.shade800,
  );

  String _activeFilter = 'Semua';
  String _sortBy = 'newest';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _filterScrollController = ScrollController();
  final ScrollController _listScrollController = ScrollController();
  String _searchQuery = '';

  bool _isLoading = true;
  bool _isBulkProcessing = false;
  List _orders = [];

  // Menyimpan dbId pesanan yang dicentang untuk aksi massal (lanjut / hapus)
  final Set<String> _selectedOrderIds = <String>{};

  final List _topPriorityOrderIds = [];
  final Set _highlightedOrderIds = {};
  final Map _highlightTimers = {};

  static const Map<String, String> _sortOptions = {
    'newest': 'Terbaru',
    'oldest': 'Terlama',
    'schedule_asc': 'Jadwal Terdekat',
    'price_desc': 'Harga Tertinggi',
    'price_asc': 'Harga Terendah',
    'customer_asc': 'Nama Pelanggan (A-Z)',
  };

  static const List _filterChips = [
    'Semua',
    'Penjemputan',
    'Pesanan Masuk',
    'Konfirmasi Harga',
    'Menunggu Pembayaran',
    'Waiting',
    'Diproses',
    'Pengantaran',
    'Menunggu Pengambilan',
    'Selesai',
  ];

  int _kiloanRatePerKg = 3000;
  int _minWeightKiloan = 7;
  int _expressFee = 5000;
  int _ironFee = 5000;

  final Map _addonPricesByName = {};
  List _satuanItemsList = [];
  List _bedCoverSizeList = [
    {'name': 'Kecil', 'price': 20000},
    {'name': 'Sedang', 'price': 30000},
    {'name': 'Besar', 'price': 40000},
  ];
  List _bonekaSizeList = [
    {'name': 'Kecil', 'price': 15000},
    {'name': 'Sedang', 'price': 20000},
    {'name': 'Besar', 'price': 30000},
  ];

  static const List _mainSequence = [
    'Konfirmasi Harga',
    'Menunggu Pembayaran',
    'Waiting',
    'Pencucian',
    'Pengeringan',
    'Penyetrikaan',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
    _initPageData();
  }

  Future<void> _initPageData() async {
    await _fetchPricingReferences();
    await _fetchOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterScrollController.dispose();
    _listScrollController.dispose();
    for (final timer in _highlightTimers.values) {
      if (timer is Timer) {
        timer.cancel();
      }
    }
    _highlightTimers.clear();
    super.dispose();
  }

  int _toInt(dynamic val, {int fallback = 0}) {
    if (val is num) return val.toInt();
    return int.tryParse((val ?? '').toString()) ?? fallback;
  }

  DateTime? _parseIndonesianSchedule(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty || cleaned == '-') return null;

    const monthMap = <String, int>{
      'januari': 1,
      'februari': 2,
      'maret': 3,
      'april': 4,
      'mei': 5,
      'juni': 6,
      'juli': 7,
      'agustus': 8,
      'september': 9,
      'oktober': 10,
      'november': 11,
      'desember': 12,
    };

    final match = RegExp(
      r'(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})(?:,\s*(\d{1,2}):(\d{2}))?',
    ).firstMatch(cleaned);
    if (match == null) return DateTime.tryParse(cleaned);

    final day = int.tryParse(match.group(1) ?? '');
    final month = monthMap[(match.group(2) ?? '').toLowerCase()];
    final year = int.tryParse(match.group(3) ?? '');
    final hour = int.tryParse(match.group(4) ?? '0') ?? 0;
    final minute = int.tryParse(match.group(5) ?? '0') ?? 0;

    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day, hour, minute);
  }

  bool _canAdvanceOrder(AdminOrderModel order) {
    return order.status != 'Selesai' && order.status != 'Dibatalkan';
  }

  bool _skipsIroning(AdminOrderModel order) {
    final serviceLower = order.rawServiceName.toLowerCase();
    final treatmentLower = order.summary.pengerjaan.toLowerCase().trim();
    return serviceLower.contains('boneka') ||
        treatmentLower == 'cuci saja' ||
        treatmentLower.contains('cuci saja');
  }

  String _nextStatusAfterWashingAndDrying(AdminOrderModel order) {
    final bool isDelivery =
        order.deliveryMethod.toLowerCase().contains('diantar kurir');
    return isDelivery ? 'Pengantaran' : 'Menunggu Pengambilan';
  }

  void _markOrderAsRecentlyAdvanced(String dbId) {
    _topPriorityOrderIds.remove(dbId);
    _topPriorityOrderIds.insert(0, dbId);
    _highlightedOrderIds.add(dbId);

    final existingTimer = _highlightTimers[dbId];
    if (existingTimer is Timer) {
      existingTimer.cancel();
    }

    _highlightTimers[dbId] = Timer(_highlightDuration, () {
      if (!mounted) return;
      setState(() {
        _highlightedOrderIds.remove(dbId);
        _highlightTimers.remove(dbId);
      });
    });
  }

  void _scrollFilterBarTo(String targetFilter) {
    if (!_filterScrollController.hasClients) return;
    final int idx = _filterChips.indexOf(targetFilter);
    if (idx < 0) return;
    final double targetOffset = (idx * 115.0).clamp(
      0.0,
      _filterScrollController.position.maxScrollExtent,
    );
    _filterScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  void _scrollOrderListToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_listScrollController.hasClients) {
        _listScrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _syncFilterToNextStatus(String nextStatus) {
    if (_activeFilter == 'Semua') {
      _scrollOrderListToTop();
      return;
    }

    String targetFilter = _activeFilter;
    if (nextStatus == 'Pencucian' ||
        nextStatus == 'Pengeringan' ||
        nextStatus == 'Penyetrikaan') {
      targetFilter = 'Diproses';
    } else if (_filterChips.contains(nextStatus)) {
      targetFilter = nextStatus;
    }

    _activeFilter = targetFilter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollFilterBarTo(targetFilter);
    });
    _scrollOrderListToTop();
  }

  Future<void> _fetchPricingReferences() async {
    try {
      final results = await Future.wait([
        _supabase.from('services').select('name, price'),
        _supabase.from('addons').select('name, price'),
        _supabase
            .from('satuan_items')
            .select('name, price')
            .order('name', ascending: true),
        _supabase
            .from('service_sizes')
            .select('category, size_name, price, sort_order')
            .order('sort_order', ascending: true),
        _supabase.from('service_settings').select().eq('id', 1).maybeSingle(),
      ]);

      if (!mounted) return;

      for (final row in List.from(results[0] as List)) {
        final name = (row['name'] ?? '').toString().toLowerCase();
        if (name.contains('kiloan')) {
          final p = _toInt(row['price'], fallback: 3000);
          if (p > 0) _kiloanRatePerKg = p;
        }
      }

      final Map addonMap = {};
      for (final row in List.from(results[1] as List)) {
        final name = (row['name'] ?? '').toString().trim().toLowerCase();
        final price = _toInt(row['price']);
        if (name.isNotEmpty) {
          addonMap[name] = price;
        }
      }

      final List satuanList = [];
      for (final row in List.from(results[2] as List)) {
        final name = (row['name'] ?? '').toString().trim();
        final price = _toInt(row['price']);
        if (name.isNotEmpty) {
          satuanList.add({'name': name, 'price': price});
        }
      }

      final List bcList = [];
      final List bnList = [];
      for (final row in List.from(results[3] as List)) {
        final cat = (row['category'] ?? '').toString().trim().toLowerCase();
        final sizeName = (row['size_name'] ?? '').toString().trim();
        final price = _toInt(row['price']);
        if (sizeName.isEmpty) continue;
        if (cat == 'bedcover') {
          bcList.add({'name': sizeName, 'price': price});
        } else if (cat == 'boneka') {
          bnList.add({'name': sizeName, 'price': price});
        }
      }

      final settingsRow = results[4] as Map<String, dynamic>?;

      setState(() {
        if (settingsRow != null) {
          final loadedMinW =
              _toInt(settingsRow['min_weight_kiloan'], fallback: 7);
          _minWeightKiloan = loadedMinW > 0 ? loadedMinW : 7;
          _expressFee = _toInt(settingsRow['express_fee'], fallback: 5000);
          _ironFee = _toInt(settingsRow['iron_fee'], fallback: 5000);
        }
        _addonPricesByName
          ..clear()
          ..addAll(addonMap);
        if (satuanList.isNotEmpty) _satuanItemsList = satuanList;
        if (bcList.isNotEmpty) _bedCoverSizeList = bcList;
        if (bnList.isNotEmpty) _bonekaSizeList = bnList;
      });
    } catch (_) {}
  }

  Future<void> _fetchOrders() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('orders')
          .select()
          .order('created_at', ascending: false);

      final dataList = List.from(response);
      if (!mounted) return;
      final List parsed = [];
      final Set<String> validIds = <String>{};
      for (final row in dataList) {
        final model = AdminOrderModel.fromMap(
          Map<String, dynamic>.from(row as Map),
          defaultMinWeightKiloan: _minWeightKiloan,
        );
        parsed.add(model);
        validIds.add(model.dbId);
      }
      setState(() {
        _orders = parsed;
        _selectedOrderIds.removeWhere((id) => !validIds.contains(id));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            'Gagal memuat pesanan: $e',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _sendStatusNotification(
      AdminOrderModel order, String newStatus) async {
    try {
      await _supabase.from('notifications').insert({
        if (order.userId != null && order.userId!.isNotEmpty)
          'user_id': order.userId,
        'order_code': order.id,
        'title': newStatus,
        'message':
            'Status pesanan ${order.id} (${order.summary.jenisLaundry}) diperbarui menjadi $newStatus.',
        'is_read': false,
      });
    } catch (_) {}
  }

  List _getFilteredOrders() {
    final List results = [];

    for (final item in _orders) {
      final o = item as AdminOrderModel;
      bool matchesFilter = false;
      if (_activeFilter == 'Semua') {
        matchesFilter = true;
      } else if (_activeFilter == 'Diproses') {
        matchesFilter = o.status == 'Pencucian' ||
            o.status == 'Pengeringan' ||
            o.status == 'Penyetrikaan';
      } else {
        matchesFilter = o.status == _activeFilter;
      }

      if (!matchesFilter) continue;

      if (_searchQuery.isNotEmpty) {
        final matchSearch = o.id.toLowerCase().contains(_searchQuery) ||
            o.customerName.toLowerCase().contains(_searchQuery);
        if (!matchSearch) continue;
      }

      results.add(o);
    }

    if (results.length > 1) {
      results.sort((a, b) {
        final orderA = a as AdminOrderModel;
        final orderB = b as AdminOrderModel;

        // Prioritas utama untuk kartu yang baru saja dimajukan tahapnya
        if (_topPriorityOrderIds.isNotEmpty) {
          final int idxA = _topPriorityOrderIds.indexOf(orderA.dbId);
          final int idxB = _topPriorityOrderIds.indexOf(orderB.dbId);
          if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
          if (idxA != -1) return -1;
          if (idxB != -1) return 1;
        }

        switch (_sortBy) {
          case 'oldest':
            final dtA =
                orderA.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final dtB =
                orderB.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return dtA.compareTo(dtB);
          case 'schedule_asc':
            final schA = _parseIndonesianSchedule(orderA.summary.jadwal);
            final schB = _parseIndonesianSchedule(orderB.summary.jadwal);
            if (schA != null && schB != null) return schA.compareTo(schB);
            if (schA != null) return -1;
            if (schB != null) return 1;
            return 0;
          case 'price_desc':
            return orderB.numericPrice.compareTo(orderA.numericPrice);
          case 'price_asc':
            return orderA.numericPrice.compareTo(orderB.numericPrice);
          case 'customer_asc':
            return orderA.customerName
                .toLowerCase()
                .compareTo(orderB.customerName.toLowerCase());
          case 'newest':
          default:
            final dtA =
                orderA.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final dtB =
                orderB.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return dtB.compareTo(dtA);
        }
      });
    }

    return results;
  }

  String _resolveNextStatus(AdminOrderModel order) {
    final current = order.status.trim();
    if (current == 'Penjemputan' || current == 'Pesanan Masuk') {
      return 'Konfirmasi Harga';
    } else if (current == 'Pengeringan' && _skipsIroning(order)) {
      return _nextStatusAfterWashingAndDrying(order);
    } else if (current == 'Penyetrikaan') {
      return _nextStatusAfterWashingAndDrying(order);
    } else if (current == 'Pengantaran' ||
        current == 'Menunggu Pengambilan') {
      return 'Selesai';
    } else {
      final int idx = _mainSequence.indexOf(current);
      if (idx != -1 && idx < _mainSequence.length - 1) {
        return _mainSequence[idx + 1].toString();
      }
    }
    return 'Selesai';
  }

  Future<void> _advanceStatus(AdminOrderModel order) async {
    final String nextStatus = _resolveNextStatus(order);

    final Map<String, dynamic> updatePayload = {'status': nextStatus};
    if (order.status == 'Menunggu Pembayaran') {
      updatePayload['payment_status'] = 'Lunas';
    }

    try {
      await _supabase
          .from('orders')
          .update(updatePayload)
          .eq('id', order.dbId);

      await _sendStatusNotification(order, nextStatus);

      if (!mounted) return;
      setState(() {
        order.status = nextStatus;
        _selectedOrderIds.remove(order.dbId);
        if (order.status != 'Penjemputan' &&
            order.status != 'Pesanan Masuk' &&
            order.status != 'Konfirmasi Harga') {
          order.isPriceLocked = true;
        }
        _markOrderAsRecentlyAdvanced(order.dbId);
        _syncFilterToNextStatus(nextStatus);
      });

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: nextStatus == 'Selesai'
              ? const Color(0xFF16A34A)
              : const Color(0xFF1F3A6E),
          duration: _snackBarDuration,
          content: Text(
            nextStatus == 'Selesai'
                ? 'Pesanan ${order.id} telah diselesaikan sepenuhnya!'
                : 'Status ${order.id} pindah ke: "$nextStatus"',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            'Gagal memperbarui status: $e',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<void> _advanceSelectedOrders(
      List<AdminOrderModel> selectedOrders) async {
    final List<AdminOrderModel> advanceableSelected =
        selectedOrders.where(_canAdvanceOrder).toList();
    if (advanceableSelected.isEmpty || _isBulkProcessing) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Lanjutkan ${advanceableSelected.length} Pesanan?',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F3A6E),
          ),
        ),
        content: Text(
          'Semua pesanan aktif yang dicentang (${advanceableSelected.length} pesanan) akan otomatis maju ke tahap berikutnya sekaligus.',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: const Color(0xFF334155),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(color: Colors.grey.shade700),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1F3A6E),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(
              'Ya, Lanjutkan Semua',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBulkProcessing = true);

    int successCount = 0;
    String? lastNextStatus;
    final Set<String> distinctNextStatuses = <String>{};

    try {
      for (final order in advanceableSelected) {
        final String nextStatus = _resolveNextStatus(order);
        final Map<String, dynamic> updatePayload = {'status': nextStatus};
        if (order.status == 'Menunggu Pembayaran') {
          updatePayload['payment_status'] = 'Lunas';
        }

        await _supabase
            .from('orders')
            .update(updatePayload)
            .eq('id', order.dbId);

        await _sendStatusNotification(order, nextStatus);

        order.status = nextStatus;
        if (order.status != 'Penjemputan' &&
            order.status != 'Pesanan Masuk' &&
            order.status != 'Konfirmasi Harga') {
          order.isPriceLocked = true;
        }
        _markOrderAsRecentlyAdvanced(order.dbId);
        _selectedOrderIds.remove(order.dbId);

        successCount++;
        lastNextStatus = nextStatus;
        distinctNextStatuses.add(nextStatus);
      }

      if (!mounted) return;
      setState(() {
        _isBulkProcessing = false;
        if (distinctNextStatuses.length == 1 && lastNextStatus != null) {
          _syncFilterToNextStatus(lastNextStatus);
        } else {
          _scrollOrderListToTop();
        }
      });

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF16A34A),
          duration: _snackBarDuration,
          content: Text(
            distinctNextStatuses.length == 1 && lastNextStatus != null
                ? '$successCount pesanan berhasil dipindahkan ke tahap "$lastNextStatus"!'
                : '$successCount pesanan berhasil dilanjutkan ke tahap berikutnya!',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBulkProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            'Berhasil $successCount pesanan, terjadi kendala: $e',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
    }
  }

  Future<bool> _deleteOrders(List<AdminOrderModel> targetOrders) async {
    if (targetOrders.isEmpty || _isBulkProcessing) return false;

    final bool isSingle = targetOrders.length == 1;
    final String titleText = isSingle
        ? 'Hapus Pesanan ${targetOrders.first.id}?'
        : 'Hapus ${targetOrders.length} Pesanan Terpilih?';
    final String bodyText = isSingle
        ? 'Pesanan bodong ${targetOrders.first.id} (${targetOrders.first.customerName}) akan dihapus permanen dari database dan tidak dapat dikembalikan.'
        : 'Sebanyak ${targetOrders.length} pesanan yang dicentang akan dihapus permanen dari database dan tidak dapat dikembalikan.';

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Icon(Icons.delete_forever_rounded,
                color: Colors.red.shade700, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titleText,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.red.shade800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          bodyText,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: const Color(0xFF334155),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(color: Colors.grey.shade700),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(
              isSingle ? 'Ya, Hapus' : 'Ya, Hapus Semua',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return false;

    setState(() => _isBulkProcessing = true);

    int deletedCount = 0;
    try {
      for (final order in targetOrders) {
        try {
          await _supabase
              .from('notifications')
              .delete()
              .eq('order_code', order.id);
        } catch (_) {}

        await _supabase.from('orders').delete().eq('id', order.dbId);

        _orders.removeWhere((e) => (e as AdminOrderModel).dbId == order.dbId);
        _selectedOrderIds.remove(order.dbId);
        _topPriorityOrderIds.remove(order.dbId);
        _highlightedOrderIds.remove(order.dbId);
        deletedCount++;
      }

      if (!mounted) return true;
      setState(() => _isBulkProcessing = false);

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          duration: _snackBarDuration,
          content: Text(
            isSingle
                ? 'Pesanan ${targetOrders.first.id} berhasil dihapus dari database.'
                : '$deletedCount pesanan bodong berhasil dihapus dari database.',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _isBulkProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            'Gagal menghapus pesanan: $e',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
          ),
        ),
      );
      return false;
    }
  }

  int _resolveAddonPriceFromDb(
    String rawLabel, {
    required int multiplier,
    required int fallback,
  }) {
    final cleaned = rawLabel
        .replaceAll(RegExp(r'\s*\(.*?\)\s*'), '')
        .trim()
        .toLowerCase();
    final unitPrice = _addonPricesByName[cleaned];
    if (unitPrice == null) return fallback;
    return _toInt(unitPrice) * multiplier;
  }

  List _buildAddonBreakdown(AdminOrderModel order) {
    final List items = [];

    if (order.summary.kecepatan.toLowerCase() == 'express') {
      items.add({
        'label': 'Layanan Express',
        'amount': _expressFee,
      });
    }

    if (order.rawServiceName.toLowerCase().contains('kiloan') &&
        order.summary.pengerjaan.toLowerCase().contains('setrika')) {
      items.add({
        'label': 'Cuci + Setrika',
        'amount': _ironFee,
      });
    }

    if (!order.summary.deterjen.toLowerCase().contains('standar')) {
      final detPrice = _resolveAddonPriceFromDb(
        order.summary.deterjen,
        multiplier: 2,
        fallback: 2000,
      );
      items.add({
        'label': 'Deterjen: ${order.summary.deterjen}',
        'amount': detPrice,
      });
    }

    if (!order.summary.pewangi.toLowerCase().contains('standar')) {
      final pewPrice = _resolveAddonPriceFromDb(
        order.summary.pewangi,
        multiplier: 3,
        fallback: 3000,
      );
      items.add({
        'label': 'Pewangi: ${order.summary.pewangi}',
        'amount': pewPrice,
      });
    }

    return items;
  }

  String _detectServiceCategory(String rawServiceName) {
    final lower = rawServiceName.toLowerCase();
    if (lower.contains('kiloan')) return 'kiloan';
    if (lower.contains('bed cover') || lower.contains('bedcover')) {
      return 'bedcover';
    }
    if (lower.contains('boneka')) return 'boneka';
    return 'satuan';
  }

  void _showConfirmPriceDialog(AdminOrderModel order) {
    final String category = _detectServiceCategory(order.rawServiceName);
    final List addonItems = _buildAddonBreakdown(order);
    int addonExtra = 0;
    for (final item in addonItems) {
      addonExtra += _toInt(item['amount']);
    }

    int effectiveWeight = order.weightOrQty < _minWeightKiloan
        ? _minWeightKiloan
        : order.weightOrQty;
    double? lastInputWeight = effectiveWeight.toDouble();
    final TextEditingController weightController = TextEditingController(
      text: effectiveWeight.toString(),
    );

    final List sizeOptions = category == 'bedcover'
        ? _bedCoverSizeList
        : (category == 'boneka' ? _bonekaSizeList : []);
    String selectedSizeName =
        sizeOptions.isNotEmpty ? sizeOptions.first['name'].toString() : 'Sedang';
    int selectedSizePrice =
        sizeOptions.isNotEmpty ? _toInt(sizeOptions.first['price']) : 0;

    if (sizeOptions.isNotEmpty) {
      for (final opt in sizeOptions) {
        if (order.rawServiceName
            .toLowerCase()
            .contains(opt['name'].toString().toLowerCase())) {
          selectedSizeName = opt['name'].toString();
          selectedSizePrice = _toInt(opt['price']);
          break;
        }
      }
    }

    String selectedSatuanName = order.rawServiceName
        .replaceFirst(RegExp(r'^Satuan:\s*', caseSensitive: false), '')
        .trim();
    int selectedSatuanPrice = (order.numericPrice - addonExtra) > 0
        ? (order.numericPrice - addonExtra)
        : 0;

    if (category == 'satuan' && _satuanItemsList.isNotEmpty) {
      dynamic matched;
      for (final item in _satuanItemsList) {
        if (selectedSatuanName
            .toLowerCase()
            .contains(item['name'].toString().toLowerCase())) {
          matched = item;
          break;
        }
      }
      final selectedItem = matched ?? _satuanItemsList.first;
      selectedSatuanName = selectedItem['name'].toString();
      selectedSatuanPrice = _toInt(selectedItem['price']);
    }

    int computeBaseSubtotal() {
      if (category == 'kiloan') return effectiveWeight * _kiloanRatePerKg;
      if (category == 'bedcover' || category == 'boneka') {
        return selectedSizePrice;
      }
      return selectedSatuanPrice;
    }

    final TextEditingController priceController = TextEditingController(
      text: (computeBaseSubtotal() + addonExtra).toString(),
    );

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void syncAutoPrice() {
              final autoTotal = computeBaseSubtotal() + addonExtra;
              priceController.text = autoTotal.toString();
            }

            void onWeightChanged(String val) {
              final normalized = val.replaceAll(',', '.').trim();
              final double? parsed = double.tryParse(normalized);
              if (parsed == null || parsed <= 0) return;

              final int rounded = parsed.round();
              final int billedKg =
                  rounded < _minWeightKiloan ? _minWeightKiloan : rounded;

              setDialogState(() {
                lastInputWeight = parsed;
                effectiveWeight = billedKg;
                syncAutoPrice();
              });
            }

            final int baseSubtotal = computeBaseSubtotal();
            String baseLineLabel;
            if (category == 'kiloan') {
              baseLineLabel =
                  (lastInputWeight != null && lastInputWeight! < _minWeightKiloan)
                      ? 'Kiloan ($lastInputWeight kg -> min. $_minWeightKiloan kg x ${AdminOrderModel._formatRupiah(_kiloanRatePerKg)})'
                      : (lastInputWeight != null &&
                              lastInputWeight != effectiveWeight.toDouble())
                          ? 'Kiloan ($lastInputWeight kg -> bulat $effectiveWeight kg x ${AdminOrderModel._formatRupiah(_kiloanRatePerKg)})'
                          : 'Kiloan ($effectiveWeight kg x ${AdminOrderModel._formatRupiah(_kiloanRatePerKg)})';
            } else if (category == 'bedcover') {
              baseLineLabel = 'Bed Cover - $selectedSizeName (1 pcs)';
            } else if (category == 'boneka') {
              baseLineLabel = 'Boneka - $selectedSizeName (1 pcs)';
            } else {
              baseLineLabel = 'Satuan: $selectedSatuanName (1 pcs)';
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Text(
                'Konfirmasi & Kunci Harga (${order.id})',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F3A6E),
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (category == 'kiloan') ...[
                      Text(
                        'Tarif ${AdminOrderModel._formatRupiah(_kiloanRatePerKg)}/kg (min. $_minWeightKiloan kg). Desimal 0,1-0,4 ke bawah; 0,5+ ke atas.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: onWeightChanged,
                        decoration: InputDecoration(
                          labelText: 'Berat Aktual (kg)',
                          hintText:
                              'Contoh: $_minWeightKiloan.4 atau $_minWeightKiloan.6',
                          suffixText: 'kg',
                          labelStyle: GoogleFonts.poppins(fontSize: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        style: GoogleFonts.poppins(fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                    ] else if (category == 'bedcover' || category == 'boneka') ...[
                      Text(
                        'Pilih Ukuran ${category == 'bedcover' ? 'Bed Cover' : 'Boneka'} (1 pcs):',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1F3A6E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: sizeOptions.map((opt) {
                          final String sName = opt['name'].toString();
                          final int sPrice = _toInt(opt['price']);
                          final bool isSelected = sName == selectedSizeName;

                          return ChoiceChip(
                            label: Text(
                              '$sName (${AdminOrderModel._formatRupiah(sPrice)})',
                            ),
                            selected: isSelected,
                            selectedColor: const Color(0xFF1F3A6E),
                            backgroundColor: const Color(0xFFF1F5F9),
                            labelStyle: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF1F3A6E),
                            ),
                            onSelected: (selected) {
                              if (!selected) return;
                              setDialogState(() {
                                selectedSizeName = sName;
                                selectedSizePrice = sPrice;
                                syncAutoPrice();
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Text(
                        'Item Laundry Satuan (1 pcs):',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1F3A6E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_satuanItemsList.isNotEmpty)
                        DropdownButtonFormField(
                          initialValue: selectedSatuanName,
                          isExpanded: true,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF1F3A6E),
                          ),
                          items: _satuanItemsList.map((item) {
                            final iName = item['name'].toString();
                            final iPrice = _toInt(item['price']);
                            return DropdownMenuItem(
                              value: iName,
                              child: Text(
                                '$iName (${AdminOrderModel._formatRupiah(iPrice)})',
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            final found = _satuanItemsList.firstWhere(
                              (e) => e['name'] == val,
                            );
                            setDialogState(() {
                              selectedSatuanName = val.toString();
                              selectedSatuanPrice = _toInt(found['price']);
                              syncAutoPrice();
                            });
                          },
                        ),
                      const SizedBox(height: 12),
                    ],

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FA),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rincian Perhitungan:',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1F3A6E),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _buildDialogBreakdownRow(
                            baseLineLabel,
                            AdminOrderModel._formatRupiah(baseSubtotal),
                          ),
                          if (addonItems.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                '- Tanpa tambahan add-on',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            )
                          else
                            ...addonItems.map(
                              (item) => _buildDialogBreakdownRow(
                                item['label'].toString(),
                                '+${AdminOrderModel._formatRupiah(_toInt(item['amount']))}',
                              ),
                            ),
                          const Divider(height: 12),
                          _buildDialogBreakdownRow(
                            'Total Otomatis',
                            AdminOrderModel._formatRupiah(
                              baseSubtotal + addonExtra,
                            ),
                            isBold: true,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    TextField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Harga Final (Rp) - Bisa Diedit',
                        hintText: 'Contoh: 35000',
                        prefixText: 'Rp ',
                        labelStyle: GoogleFonts.poppins(fontSize: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1F3A6E),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: Colors.grey.shade700),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F3A6E),
                  ),
                  onPressed: () async {
                    final digitsOnly =
                        priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
                    final int parsedPrice = int.tryParse(digitsOnly) ?? 0;

                    if (parsedPrice <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.red.shade700,
                          content: Text(
                            'Masukkan nominal harga yang valid!',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                      return;
                    }

                    final int updatedWeight =
                        category == 'kiloan' ? effectiveWeight : 1;
                    String updatedServiceName = order.rawServiceName;
                    if (category == 'bedcover') {
                      updatedServiceName = 'Bed Cover ($selectedSizeName)';
                    } else if (category == 'boneka') {
                      updatedServiceName = 'Boneka ($selectedSizeName)';
                    } else if (category == 'satuan') {
                      updatedServiceName = 'Satuan: $selectedSatuanName';
                    }

                    try {
                      await _supabase.from('orders').update({
                        'service_name': updatedServiceName,
                        'weight_or_qty': updatedWeight,
                        'total_price': parsedPrice,
                        'status': 'Menunggu Pembayaran',
                      }).eq('id', order.dbId);

                      await _sendStatusNotification(
                        order,
                        'Menunggu Pembayaran',
                      );

                      if (!mounted) return;
                      Navigator.pop(dialogContext);

                      setState(() {
                        order.rawServiceName = updatedServiceName;
                        order.weightOrQty = updatedWeight;
                        order.numericPrice = parsedPrice;
                        order.finalPrice =
                            AdminOrderModel._formatRupiah(parsedPrice);
                        order.isPriceLocked = true;
                        order.status = 'Menunggu Pembayaran';
                        _selectedOrderIds.remove(order.dbId);
                        _markOrderAsRecentlyAdvanced(order.dbId);
                        _syncFilterToNextStatus('Menunggu Pembayaran');
                      });

                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF16A34A),
                          duration: _snackBarDuration,
                          content: Text(
                            'Tagihan dikonfirmasi (${order.finalPrice}) & pindah ke Menunggu Pembayaran.',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.red.shade700,
                          content: Text(
                            'Gagal menyimpan harga: $e',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                    }
                  },
                  child: Text(
                    'Konfirmasi & Kunci Harga',
                    style: GoogleFonts.poppins(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDialogBreakdownRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
                color: const Color(0xFF1F3A6E),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: const Color(0xFF1F3A6E),
            ),
          ),
        ],
      ),
    );
  }

  void _showDetailDialog(AdminOrderModel order) {
    bool isPickUp = order.pickupMethod.toLowerCase().contains('penjemputan');
    bool showPickUpSection = isPickUp && order.status == 'Penjemputan';

    showDialog(
      context: context,
      builder: (detailDialogContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text(
            'Detail Pesanan (${order.id})',
            style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1F3A6E)),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Pelanggan: ${order.customerName}',
                      style: GoogleFonts.poppins(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Text('Tanggal: ${order.orderDate}',
                      style: GoogleFonts.poppins(
                          fontSize: 11, color: Colors.grey.shade600)),
                  const Divider(height: 16),
                  if (showPickUpSection) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Informasi Penjemputan',
                              style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E))),
                          _buildInfoRow('Jadwal', order.summary.jadwal),
                          _buildInfoRow('Alamat', order.summary.alamat),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  _buildInfoRow('Layanan', order.summary.jenisLaundry),
                  _buildInfoRow('Kecepatan', order.summary.kecepatan),
                  _buildInfoRow('Pengerjaan', order.summary.pengerjaan),
                  _buildInfoRow('Deterjen', order.summary.deterjen),
                  _buildInfoRow('Pewangi', order.summary.pewangi),
                  _buildInfoRow('Metode', order.summary.metode),
                  const Divider(height: 16),
                  Text('Rincian Biaya:',
                      style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1F3A6E))),
                  const SizedBox(height: 4),
                  ...order.summary.biaya.map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          '${item.label}: ${item.amount}',
                          style: GoogleFonts.poppins(
                              fontSize: 11, color: Colors.grey.shade700),
                        ),
                      )),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Harga Final:',
                          style: GoogleFonts.poppins(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                      Text(order.finalPrice,
                          style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1F3A6E))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton.icon(
              onPressed: () async {
                final deleted = await _deleteOrders([order]);
                if (deleted && detailDialogContext.mounted) {
                  Navigator.pop(detailDialogContext);
                }
              },
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 16,
                color: Colors.red.shade700,
              ),
              label: Text(
                'Hapus Pesanan',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.red.shade700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(detailDialogContext),
              child: Text('Tutup',
                  style: GoogleFonts.poppins(color: const Color(0xFF1F3A6E))),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSortDropdown() {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _sortBy,
          icon: const Icon(
            Icons.sort_rounded,
            size: 16,
            color: Color(0xFF1F3A6E),
          ),
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1F3A6E),
          ),
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(10),
          items: _sortOptions.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(entry.value),
            );
          }).toList(),
          onChanged: (val) {
            if (val == null || val == _sortBy) return;
            setState(() {
              _sortBy = val;
              _topPriorityOrderIds.clear();
            });
            _scrollOrderListToTop();
          },
        ),
      ),
    );
  }

  Widget _buildBulkSelectionBar(List<AdminOrderModel> visibleOrderModels) {
    final List<AdminOrderModel> selectedVisibleOrders = visibleOrderModels
        .where((o) => _selectedOrderIds.contains(o.dbId))
        .toList();
    final List<AdminOrderModel> advanceableSelected =
        selectedVisibleOrders.where(_canAdvanceOrder).toList();
    final int selectedCount = selectedVisibleOrders.length;
    final bool allSelected = visibleOrderModels.isNotEmpty &&
        selectedCount == visibleOrderModels.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 8,
        children: [
          InkWell(
            onTap: _isBulkProcessing
                ? null
                : () {
                    setState(() {
                      if (allSelected) {
                        for (final o in visibleOrderModels) {
                          _selectedOrderIds.remove(o.dbId);
                        }
                      } else {
                        for (final o in visibleOrderModels) {
                          _selectedOrderIds.add(o.dbId);
                        }
                      }
                    });
                  },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: allSelected,
                      tristate: selectedCount > 0 && !allSelected,
                      activeColor: const Color(0xFF1F3A6E),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      onChanged: _isBulkProcessing
                          ? null
                          : (_) {
                              setState(() {
                                if (allSelected) {
                                  for (final o in visibleOrderModels) {
                                    _selectedOrderIds.remove(o.dbId);
                                  }
                                } else {
                                  for (final o in visibleOrderModels) {
                                    _selectedOrderIds.add(o.dbId);
                                  }
                                }
                              });
                            },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    allSelected
                        ? 'Batal Pilih (${visibleOrderModels.length})'
                        : 'Pilih Semua (${visibleOrderModels.length})',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1F3A6E),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selectedCount > 0 && advanceableSelected.isNotEmpty)
            ElevatedButton.icon(
              onPressed: _isBulkProcessing
                  ? null
                  : () => _advanceSelectedOrders(advanceableSelected),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F3A6E),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              icon: _isBulkProcessing
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.done_all_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
              label: Text(
                _isBulkProcessing
                    ? 'Memproses...'
                    : 'Lanjut Semua (${advanceableSelected.length}) ->',
                style: _cardActionBtnStyle,
              ),
            ),
          if (selectedCount > 0)
            OutlinedButton.icon(
              onPressed: _isBulkProcessing
                  ? null
                  : () => _deleteOrders(selectedVisibleOrders),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                side: BorderSide(color: Colors.red.shade300),
                backgroundColor: const Color(0xFFFEF2F2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 15,
                color: Colors.red.shade700,
              ),
              label: Text(
                'Hapus ($selectedCount)',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.red.shade700,
                ),
              ),
            ),
          _buildSortDropdown(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleOrders = _getFilteredOrders();
    final List<AdminOrderModel> visibleOrderModels =
        visibleOrders.map((e) => e as AdminOrderModel).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFD),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD6EFFB),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF1F3A6E), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Manajemen Pesanan',
          style: _appBarTitleStyle,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF1F3A6E)),
            tooltip: 'Muat Ulang',
            onPressed: () {
              _fetchOrders();
              _fetchPricingReferences();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            color: const Color(0xFFEAF6FC),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Cari ID Pesanan atau Nama Cust...',
                hintStyle: _searchHintStyle,
                prefixIcon: const Icon(Icons.search,
                    color: Color(0xFF1F3A6E), size: 20),
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              style: _searchInputStyle,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const Color(0xFFEAF6FC),
            child: SingleChildScrollView(
              controller: _filterScrollController,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filterChips.map((filter) {
                  final String filterLabel = filter.toString();
                  final isSelected = _activeFilter == filterLabel;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filterLabel),
                      selected: isSelected,
                      selectedColor: const Color(0xFF1F3A6E),
                      backgroundColor: Colors.white,
                      labelStyle:
                          isSelected ? _chipSelectedStyle : _chipUnselectedStyle,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _activeFilter = filterLabel;
                            _selectedOrderIds.clear();
                          });
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          if (!_isLoading && visibleOrderModels.isNotEmpty)
            _buildBulkSelectionBar(visibleOrderModels),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF1F3A6E)),
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      await _fetchPricingReferences();
                      await _fetchOrders();
                    },
                    color: const Color(0xFF1F3A6E),
                    child: visibleOrders.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.5,
                                child: Center(
                                  child: Text(
                                    'Tidak ada pesanan yang sesuai',
                                    style: _emptyStateStyle,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            controller: _listScrollController,
                            cacheExtent: 500,
                            padding: const EdgeInsets.all(16),
                            itemCount: visibleOrders.length,
                            itemBuilder: (context, index) {
                              final order =
                                  visibleOrders[index] as AdminOrderModel;
                              return KeyedSubtree(
                                key: ValueKey(order.dbId),
                                child: _buildAdminOrderCard(order),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminOrderCard(AdminOrderModel order) {
    final bool isHighlighted = _highlightedOrderIds.contains(order.dbId);
    final bool canAdvance = _canAdvanceOrder(order);
    final bool isChecked = _selectedOrderIds.contains(order.dbId);

    String buttonText = 'Lanjut Tahap Berikutnya ->';
    if (order.status == 'Penjemputan') {
      buttonText = 'Selesai Jemput ->';
    } else if (order.status == 'Pesanan Masuk') {
      buttonText = 'Cucian Diterima ->';
    } else if (order.status == 'Menunggu Pembayaran') {
      buttonText = 'Konfirmasi Pembayaran ->';
    } else if (order.status == 'Pengantaran' ||
        order.status == 'Menunggu Pengambilan') {
      buttonText = 'Selesai';
    }

    final TextStyle statusStyle = order.status == 'Selesai'
        ? _cardStatusDoneStyle
        : order.status == 'Dibatalkan'
            ? _cardStatusCancelStyle
            : _cardStatusDefaultStyle;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isChecked
            ? const Color(0xFFEFF6FF)
            : isHighlighted
                ? const Color(0xFFF0F9FF)
                : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isChecked
              ? const Color(0xFF1F3A6E)
              : isHighlighted
                  ? const Color(0xFF0284C7)
                  : const Color(0xFFCBD5E1),
          width: (isChecked || isHighlighted) ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: isChecked,
                          activeColor: const Color(0xFF1F3A6E),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          onChanged: _isBulkProcessing
                              ? null
                              : (val) {
                                  setState(() {
                                    if (val == true) {
                                      _selectedOrderIds.add(order.dbId);
                                    } else {
                                      _selectedOrderIds.remove(order.dbId);
                                    }
                                  });
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.id,
                              style: _cardIdStyle,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              order.orderDate,
                              style: _cardDateStyle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: order.status == 'Selesai'
                        ? const Color(0xFFDCFCE7)
                        : order.status == 'Dibatalkan'
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFE3EEF3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    order.status,
                    style: statusStyle,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.summary.jenisLaundry,
                        style: _cardServiceStyle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pelanggan: ${order.customerName}',
                        style: _cardCustomerStyle,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Total Biaya',
                      style: _cardPriceLabelStyle,
                    ),
                    Text(
                      order.finalPrice,
                      style: _cardPriceValueStyle,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: () => _showDetailDialog(order),
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFE2E8F0),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(
                    'Detail Pesanan',
                    style: _cardDetailBtnStyle,
                  ),
                ),
                if (order.status == 'Konfirmasi Harga')
                  TextButton.icon(
                    onPressed: () => _showConfirmPriceDialog(order),
                    icon: const Icon(Icons.check_circle_outline,
                        size: 14, color: Color(0xFF263F73)),
                    label: Text('Kunci Harga', style: _cardLockPriceStyle),
                    style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8)),
                  ),
                if (canAdvance)
                  ElevatedButton(
                    onPressed: () => _advanceStatus(order),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1F3A6E),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                    child: Text(
                      buttonText,
                      style: _cardActionBtnStyle,
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: order.status == 'Selesai'
                          ? Colors.green.shade100
                          : Colors.red.shade100,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      order.status == 'Selesai'
                          ? 'Selesai 100%'
                          : 'Dibatalkan',
                      style: order.status == 'Selesai'
                          ? _cardBadgeDoneStyle
                          : _cardBadgeCancelStyle,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              label,
              style: _cardDateStyle,
            ),
          ),
          const Text(': ', style: TextStyle(color: Colors.grey)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1F3A6E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}