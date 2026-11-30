import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'order_confirmation_page.dart';

class _C {
  static const headerBlue = Color(0xFFD6EFFB);
  static const navy = Color(0xFF1F3A6E);
  static const button = Color(0xFF263F73);
  static const border = Color(0xFFB9D3DF);
  static const cancelRed = Color(0xFFD63031);
}

class OrderDetailArgs {
  final String id;
  final String date;
  final OrderSummary? summary;
  final dynamic rowId;
  final String? rawStatus;
  final bool isPaid;
  final bool canCancel;

  const OrderDetailArgs({
    required this.id,
    required this.date,
    this.summary,
    this.rowId,
    this.rawStatus,
    this.isPaid = false,
    this.canCancel = false,
  });
}

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key});

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  bool _isCancelling = false;
  bool _isLoadedFromDb = false;

  int _kiloanRatePerKg = 3000;
  final Map<String, int> _addonPricesByName = {};
  Map<String, dynamic>? _dbOrderRow;

  static const OrderSummary _dummySummary = OrderSummary(
    jenisLaundry: 'Kiloan',
    kecepatan: 'Reguler',
    pengerjaan: 'Cuci + Setrika',
    deterjen: 'Standar / Bawa Sendiri',
    pewangi: 'Standar / Bawa Sendiri',
    metode: 'Antar Jemput Driver',
    jadwal: '-',
    alamat: '-',
    biaya: [],
    subtotal: 'Rp0',
  );

  int _toInt(dynamic val, {int fallback = 0}) {
    if (val is num) return val.toInt();
    return int.tryParse((val ?? '').toString()) ?? fallback;
  }

  String _formatRupiah(int amount) {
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

  int _resolveAddonPrice(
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
    return unitPrice * multiplier;
  }

  Future<void> _loadOrderAndPricing(String orderId, dynamic rowId) async {
    if (_isLoadedFromDb) return;
    _isLoadedFromDb = true;

    try {
      final client = Supabase.instance.client;
      final servicesData =
          await client.from('services').select('name, price');
      final addonsData = await client.from('addons').select('name, price');
      final orderData = rowId != null
          ? await client.from('orders').select().eq('id', rowId).maybeSingle()
          : await client
              .from('orders')
              .select()
              .eq('order_code', orderId)
              .maybeSingle();

      if (!mounted) return;

      for (final row in servicesData) {
        final name = (row['name'] ?? '').toString().toLowerCase();
        if (name.contains('kiloan')) {
          final p = _toInt(row['price'], fallback: 3000);
          if (p > 0) _kiloanRatePerKg = p;
        }
      }

      final Map<String, int> addonMap = {};
      for (final row in addonsData) {
        final name = (row['name'] ?? '').toString().trim().toLowerCase();
        final price = _toInt(row['price']);
        if (name.isNotEmpty) {
          addonMap[name] = price;
        }
      }

      setState(() {
        _addonPricesByName
          ..clear()
          ..addAll(addonMap);
        if (orderData != null) {
          _dbOrderRow = orderData;
        }
      });
    } catch (_) {}
  }

  List<CostItem> _buildDetailedCostItems({
    required String serviceName,
    required int weightOrQty,
    required String speed,
    required String treatment,
    required String detergent,
    required String perfume,
    required int totalPrice,
  }) {
    final List<CostItem> addons = [];
    int addonSum = 0;

    if (speed.toLowerCase() == 'express') {
      addons.add(CostItem('Layanan Express', '+${_formatRupiah(5000)}'));
      addonSum += 5000;
    }

    if (serviceName.toLowerCase().contains('kiloan') &&
        treatment.toLowerCase().contains('setrika')) {
      addons.add(CostItem('Layanan Cuci + Setrika', '+${_formatRupiah(5000)}'));
      addonSum += 5000;
    }

    if (!detergent.toLowerCase().contains('standar') &&
        detergent != '-' &&
        detergent.trim().isNotEmpty) {
      final detPrice = _resolveAddonPrice(
        detergent,
        multiplier: 2,
        fallback: 2000,
      );
      addons.add(CostItem('Deterjen ($detergent)', '+${_formatRupiah(detPrice)}'));
      addonSum += detPrice;
    }

    if (!perfume.toLowerCase().contains('standar') &&
        perfume != '-' &&
        perfume.trim().isNotEmpty) {
      final pewPrice = _resolveAddonPrice(
        perfume,
        multiplier: 3,
        fallback: 3000,
      );
      addons.add(CostItem('Pewangi ($perfume)', '+${_formatRupiah(pewPrice)}'));
      addonSum += pewPrice;
    }

    final lowerSvc = serviceName.toLowerCase();
    final bool isKiloan = lowerSvc.contains('kiloan');
    final bool isPendingQuote = totalPrice <= 0 &&
        (lowerSvc.contains('bed cover') ||
            lowerSvc.contains('bedcover') ||
            lowerSvc.contains('boneka'));

    final List<CostItem> items = [];
    if (isKiloan) {
      final int kg = weightOrQty < 7 ? 7 : weightOrQty;
      final int base = kg * _kiloanRatePerKg;
      items.add(
        CostItem(
          'Laundry Kiloan ($kg kg × ${_formatRupiah(_kiloanRatePerKg)})',
          _formatRupiah(base),
        ),
      );
    } else if (isPendingQuote) {
      items.add(CostItem('$serviceName (1 pcs)', 'Menunggu Admin'));
    } else {
      final int derivedBase = totalPrice - addonSum;
      final int base = derivedBase > 0 ? derivedBase : totalPrice;
      items.add(CostItem('$serviceName (1 pcs)', _formatRupiah(base)));
    }

    items.addAll(addons);
    return items;
  }

  bool _canCancelOrder(OrderDetailArgs? args) {
    if (args == null) return false;
    if (args.isPaid || !args.canCancel) return false;

    final statusLower = (args.rawStatus ?? '').toLowerCase();
    if (statusLower.contains('batal') || statusLower == 'selesai') {
      return false;
    }
    return true;
  }

  Future<void> _handleCancelOrder(
    BuildContext context,
    OrderDetailArgs args,
  ) async {
    if (_isCancelling || !_canCancelOrder(args)) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Batalkan Pesanan?',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _C.navy,
          ),
        ),
        content: Text(
          'Yakin ingin membatalkan pesanan ${args.id}? Status pesanan akan berubah menjadi Dibatalkan.',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: _C.navy,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Kembali',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _C.cancelRed,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Ya, Batalkan',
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

    setState(() => _isCancelling = true);

    try {
      final client = Supabase.instance.client;

      final row = args.rowId != null
          ? await client
              .from('orders')
              .select('payment_status, status')
              .eq('id', args.rowId)
              .maybeSingle()
          : await client
              .from('orders')
              .select('payment_status, status')
              .eq('order_code', args.id)
              .maybeSingle();

      final paymentStatus =
          (row?['payment_status'] ?? '').toString().trim().toLowerCase();
      final dbStatus = (row?['status'] ?? '').toString().trim().toLowerCase();

      if (paymentStatus == 'lunas' ||
          dbStatus.contains('batal') ||
          dbStatus == 'selesai') {
        if (!mounted) return;
        setState(() => _isCancelling = false);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(
              paymentStatus == 'lunas'
                  ? 'Pesanan yang sudah dibayar tidak dapat dibatalkan.'
                  : 'Pesanan tidak dapat dibatalkan.',
              style: GoogleFonts.poppins(fontSize: 12),
            ),
          ),
        );
        return;
      }

      if (args.rowId != null) {
        await client
            .from('orders')
            .update({'status': 'Dibatalkan'})
            .eq('id', args.rowId)
            .neq('payment_status', 'Lunas');
      } else {
        await client
            .from('orders')
            .update({'status': 'Dibatalkan'})
            .eq('order_code', args.id)
            .neq('payment_status', 'Lunas');
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Pesanan ${args.id} berhasil dibatalkan.',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
        ),
      );
      navigator.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            'Gagal membatalkan pesanan: $e',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final raw = ModalRoute.of(context)?.settings.arguments;

    String orderId = '#LKN4wa123';
    String orderDate = '-';
    String badgeStatus = 'Diproses';
    OrderSummary s = _dummySummary;
    OrderDetailArgs? detailArgs;
    dynamic rowId;

    if (raw is OrderDetailArgs) {
      detailArgs = raw;
      rowId = raw.rowId;
      orderId = raw.id;
      orderDate = raw.date;
      s = raw.summary ?? _dummySummary;
      if (raw.rawStatus != null && raw.rawStatus!.trim().isNotEmpty) {
        badgeStatus = raw.rawStatus!;
      }
    } else if (raw is Map<String, dynamic>) {
      rowId = raw['dbId'];
      orderId = raw['orderId']?.toString() ?? orderId;
      orderDate = raw['estimate']?.toString() ?? orderDate;
      if (raw['status'] != null && raw['status'].toString().trim().isNotEmpty) {
        badgeStatus = raw['status'].toString();
      }
      final rawSvc = raw['serviceName']?.toString() ?? 'Laundry Kiloan';
      final rawWeightInt = _toInt(
        (raw['weight'] ?? '7').toString().replaceAll(RegExp(r'[^0-9]'), ''),
        fallback: 7,
      );
      final rawTotalInt = _toInt(
        (raw['totalPrice'] ?? '0').toString().replaceAll(RegExp(r'[^0-9]'), ''),
      );
      final speed = raw['speed']?.toString() ?? 'Reguler';
      final treatment = raw['treatment']?.toString() ?? 'Cuci + Setrika';
      final detergent =
          raw['detergent']?.toString() ?? 'Standar / Bawa Sendiri';
      final perfume = raw['perfume']?.toString() ?? 'Standar / Bawa Sendiri';

      s = OrderSummary(
        jenisLaundry: rawSvc,
        kecepatan: speed,
        pengerjaan: treatment,
        deterjen: detergent,
        pewangi: perfume,
        metode: raw['method']?.toString() ?? 'Antar Jemput Driver',
        jadwal: raw['estimate']?.toString() ?? orderDate,
        alamat: raw['address']?.toString() ?? '-',
        weightOrQty: rawWeightInt,
        estimatedTotal: rawTotalInt,
        biaya: _buildDetailedCostItems(
          serviceName: rawSvc,
          weightOrQty: rawWeightInt,
          speed: speed,
          treatment: treatment,
          detergent: detergent,
          perfume: perfume,
          totalPrice: rawTotalInt,
        ),
        subtotal: rawTotalInt > 0
            ? _formatRupiah(rawTotalInt)
            : 'Menunggu Review Admin',
      );
    }

    if (!_isLoadedFromDb && orderId != '#LKN4wa123') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadOrderAndPricing(orderId, rowId);
      });
    }

    if (_dbOrderRow != null) {
      final row = _dbOrderRow!;
      final rawSvc = (row['service_name'] ?? s.jenisLaundry).toString();
      final isKiloan = rawSvc.toLowerCase().contains('kiloan');
      final wQty = _toInt(row['weight_or_qty'], fallback: isKiloan ? 7 : 1);
      final speed = (row['speed'] ?? s.kecepatan).toString();
      final treatment = (row['treatment'] ?? s.pengerjaan).toString();
      final detergent = (row['detergent_name'] ?? s.deterjen).toString();
      final perfume = (row['perfume_name'] ?? s.pewangi).toString();
      final pickup = (row['pickup_method'] ?? 'Penjemputan').toString();
      final delivery = (row['delivery_method'] ?? 'Diantar Kurir').toString();
      final totalInt = _toInt(row['total_price']);
      badgeStatus = (row['status'] ?? badgeStatus).toString();

      final unitText = isKiloan ? '$wQty kg' : '1 pcs';
      s = OrderSummary(
        jenisLaundry: '$rawSvc ($unitText)',
        kecepatan: speed,
        pengerjaan: treatment,
        deterjen: detergent,
        pewangi: perfume,
        metode: 'Jemput: $pickup • Kirim: $delivery',
        jadwal: (row['pickup_schedule'] ?? s.jadwal).toString(),
        alamat: (row['address'] ?? s.alamat).toString(),
        weightOrQty: wQty,
        estimatedTotal: totalInt,
        biaya: _buildDetailedCostItems(
          serviceName: rawSvc,
          weightOrQty: wQty,
          speed: speed,
          treatment: treatment,
          detergent: detergent,
          perfume: perfume,
          totalPrice: totalInt,
        ),
        subtotal:
            totalInt > 0 ? _formatRupiah(totalInt) : 'Menunggu Review Admin',
      );
    }

    final bool isCancelled = badgeStatus.toLowerCase().contains('batal');
    final bool showCancelButton = _canCancelOrder(detailArgs);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No. Pesanan $orderId',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: _C.navy,
                            ),
                          ),
                          Text(
                            orderDate,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: _C.navy,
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
                          color: isCancelled
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFE9D5FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badgeStatus,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isCancelled
                                ? _C.cancelRed
                                : const Color(0xFF7E22CE),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildDetailBox(s),
                  const SizedBox(height: 20),
                  _buildCostSection(s),
                  const SizedBox(height: 20),
                  _buildBottomActionButtons(
                    context,
                    orderId,
                    s,
                    badgeStatus,
                    showCancelButton,
                    detailArgs,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _C.headerBlue,
      padding: EdgeInsets.fromLTRB(
        12,
        MediaQuery.of(context).padding.top + 14,
        20,
        14,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            behavior: HitTestBehavior.opaque,
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: _C.navy,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Detail Pesanan',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _C.navy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailBox(OrderSummary s) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailRow('Jenis Laundry', s.jenisLaundry),
          _DetailRow('Kecepatan Layanan', s.kecepatan),
          _DetailRow('Pengerjaan', s.pengerjaan),
          _DetailRow('Deterjen', s.deterjen),
          _DetailRow('Pewangi', s.pewangi),
          _DetailRow('Metode Pengantaran', s.metode),
          _DetailRow('Jadwal Penjemputan / Siap', s.jadwal),
          _DetailRow('Alamat', s.alamat),
        ],
      ),
    );
  }

  Widget _buildCostSection(OrderSummary s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rincian Biaya',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _C.navy,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _C.border),
          ),
          child: Column(
            children: [
              for (final item in s.biaya)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.label,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: _C.navy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.amount,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _C.navy,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Total',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _C.navy,
              ),
            ),
            Text(
              s.subtotal,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _C.navy,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomActionButtons(
    BuildContext context,
    String orderId,
    OrderSummary s,
    String badgeStatus,
    bool showCancelButton,
    OrderDetailArgs? detailArgs,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pushNamed(
                context,
                '/chat-room',
                arguments: {
                  'orderId': orderId,
                  'serviceName': s.jenisLaundry,
                  'status': badgeStatus,
                },
              );
            },
            icon: const Icon(
              Icons.chat_bubble_outline_rounded,
              size: 18,
              color: Colors.white,
            ),
            label: Text(
              'Tanya Admin Pesanan Ini',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _C.button,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton(
            onPressed: () => Navigator.pushNamed(context, '/booking'),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _C.button, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Pesan Lagi',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _C.button,
              ),
            ),
          ),
        ),
        if (showCancelButton && detailArgs != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton(
              onPressed: _isCancelling
                  ? null
                  : () => _handleCancelOrder(context, detailArgs),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _C.cancelRed, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                _isCancelling ? 'Membatalkan...' : 'Batalkan Pesanan',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _C.cancelRed,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _C.navy,
              height: 1.3,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: _C.navy,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}