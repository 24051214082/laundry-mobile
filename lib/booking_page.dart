import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'order_confirmation_page.dart';
import 'user_profile_store.dart';

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  // Nama Layanan yang diterima dari Homepage
  String _selectedService = 'Laundry Kiloan';
  bool _isInit = true;
  bool _isLoadingOptions = true;

  // Tarif dasar layanan & pengaturan tambahan dari Supabase (fallback default)
  int _minBeratKiloan = 7;
  int _tarifMinimumKiloan = 21000;
  int _biayaExpress = 5000;
  int _biayaSetrika = 5000;

  final Map<dynamic, int> _hargaLayanan = {
    'Laundry Kiloan': 21000,
    'Laundry Satuan': 15000,
    'Bed Cover': 25000,
    'Boneka': 15000,
  };
  final Map<String, String> _serviceIds = {};

  // Sub-kategori khusus Satuan (diambil dari tabel `satuan_items`)
  String _barangSatuan = 'Kaos';
  Map<dynamic, int> _hargaSatuan = {
    'Kaos': 15000,
    'Kemeja': 15000,
    'Celana Pendek': 15000,
    'Celana Panjang': 17000,
    'Jeans': 20000,
    'Jas': 30000,
    'Handuk': 15000,
    'Set Seprei': 25000,
  };
  List _bedCoverOptions = [
    {'size': 'Kecil', 'price': 20000},
    {'size': 'Sedang', 'price': 30000},
    {'size': 'Besar', 'price': 40000},
  ];

  List _bonekaOptions = [
    {'size': 'Kecil', 'price': 15000},
    {'size': 'Sedang', 'price': 20000},
    {'size': 'Besar', 'price': 30000},
  ];

  // Harga paket takaran add-on:
  // Deterjen = 2 saset/takar per pencucian (Rp2.000)
  // Pewangi  = 3 saset/takar per pencucian (Rp3.000)
  static const int _hargaPaketDeterjen = 2000;
  static const int _hargaPaketPewangi = 3000;

  // Daftar Deterjen & Pewangi tersedia dari tabel `addons` (is_available == true)
  final List<dynamic> _deterjenOptions = [
    {'name': 'Rinso Gentle', 'price': _hargaPaketDeterjen},
    {'name': 'Attack Higienis', 'price': _hargaPaketDeterjen},
  ];

  final List<dynamic> _pewangiOptions = [
    {'name': 'Molto Floral', 'price': _hargaPaketPewangi},
    {'name': 'Downy Mystique', 'price': _hargaPaketPewangi},
    {'name': 'So Klin Pelembut', 'price': _hargaPaketPewangi},
  ];

  // Kecepatan Layanan
  String _kecepatan = 'Reguler';

  // Jenis Pengerjaan
  String _pengerjaan = 'Cuci + Setrika';

  // Deterjen & Pewangi (Diberi nama merk)
  String _deterjen = 'tanpa';
  String _pewangi = 'tanpa';

  // Metode Pengantaran
  String _metode = 'Penjemputan';

  // Metode Pengiriman (cucian bersih kembali ke pelanggan)
  String _pengiriman = 'Diantar Kurir';

  // Alamat Tetap Laundry
  String _alamatLaundryOutlet =
      'Jl. Ketintang Baru No. 12, Wonokromo, Surabaya (Depan UNESA Ketintang)';

  // Controllers & pelacakan perubahan manual alamat
  late final TextEditingController _alamatPengantaran;
  late final TextEditingController _alamatPenjemputan;
  late final TextEditingController _alamatPengiriman;
  final TextEditingController _catatan = TextEditingController();

  String _lastSyncedProfileAddress = '';
  bool _isPickupAddressManuallyEdited = false;
  bool _isDeliveryAddressManuallyEdited = false;

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;

  void _initDefaultSchedule() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (now.hour < 8) {
      _selectedDate = today;
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
    } else if (now.hour >= 20) {
      _selectedDate = today.add(const Duration(days: 1));
      _selectedTime = const TimeOfDay(hour: 9, minute: 0);
    } else {
      _selectedDate = today;
      final nextHour = (now.hour + 1).clamp(9, 20);
      _selectedTime = TimeOfDay(hour: nextHour, minute: 0);
    }
  }

  void _handleProfileStoreChanged() {
    if (!mounted) return;
    final currentProfileAddress = UserProfileStore.instance.address.trim();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (currentProfileAddress == _lastSyncedProfileAddress) {
        setState(() {});
        return;
      }

      setState(() {
        _lastSyncedProfileAddress = currentProfileAddress;
        if (!_isPickupAddressManuallyEdited &&
            currentProfileAddress.isNotEmpty) {
          _alamatPenjemputan.text = currentProfileAddress;
        }
        if (!_isDeliveryAddressManuallyEdited &&
            currentProfileAddress.isNotEmpty) {
          _alamatPengiriman.text = currentProfileAddress;
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    _initDefaultSchedule();
    _alamatPengantaran = TextEditingController(text: _alamatLaundryOutlet);

    final alamatUtama = UserProfileStore.instance.address.trim();
    _lastSyncedProfileAddress = alamatUtama;
    _alamatPenjemputan = TextEditingController(text: alamatUtama);
    _alamatPengiriman = TextEditingController(text: alamatUtama);

    UserProfileStore.instance.addListener(_handleProfileStoreChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      UserProfileStore.instance.syncFromSupabase();
      _loadBookingOptionsFromSupabase();
    });
  }

  int _parseIntPrice(dynamic rawPrice, int fallback) {
    if (rawPrice is int) return rawPrice;
    if (rawPrice is double) return rawPrice.round();
    return int.tryParse(rawPrice?.toString() ?? '') ?? fallback;
  }

  Future<void> _loadBookingOptionsFromSupabase() async {
    try {
      final client = Supabase.instance.client;

      // 1. Ambil layanan dari tabel `services`
      final servicesData = await client.from('services').select();
      if (!mounted) return;

      // 2. Ambil item satuan dari tabel `satuan_items`
      final satuanData = await client.from('satuan_items').select();
      if (!mounted) return;

      // 3. Ambil add-on yang tersedia saja (is_available == true) dari tabel `addons`
      final addonsData =
          await client.from('addons').select().eq('is_available', true);
      if (!mounted) return;

      // 4. Ambil daftar ukuran Bed Cover & Boneka dari `service_sizes`
      final sizesData = await client
          .from('service_sizes')
          .select()
          .order('sort_order', ascending: true);
      if (!mounted) return;

      // 5. Ambil pengaturan tambahan (minimum berat, tarif minimum, express, setrika)
      final settingsRow = await client
          .from('service_settings')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (!mounted) return;
      // 6. Ambil alamat outlet dari kolom `address` akun admin di tabel `users`
            final adminRow = await client
                .from('users')
                .select('address')
                .eq('role', 'admin')
                .limit(1)
                .maybeSingle();
            if (!mounted) return;

      setState(() {
        int kiloanRatePerKg = 3000;
        if (servicesData.isNotEmpty) {
          for (final row in servicesData) {
            final id = (row['id'] ?? '').toString().trim();
            final name = (row['name'] ?? '').toString().trim();
            final price = _parseIntPrice(row['price'], 0);
            if (name.isNotEmpty && id.isNotEmpty) {
              _serviceIds[name] = id;
            }
            if (name.isNotEmpty && price > 0) {
              _hargaLayanan[name] = price;
              if (name.toLowerCase().contains('kiloan')) {
                kiloanRatePerKg = price;
              }
            }
          }
        }
        if (adminRow != null) {
                  final loadedAdminAddr = (adminRow['address'] ?? '').toString().trim();
                  if (loadedAdminAddr.isNotEmpty) {
                    _alamatLaundryOutlet = loadedAdminAddr;
                    _alamatPengantaran.text = loadedAdminAddr;
                  }
                }
        if (settingsRow != null) {
          _minBeratKiloan =
              _parseIntPrice(settingsRow['min_weight_kiloan'], 7);
          _tarifMinimumKiloan = _parseIntPrice(
            settingsRow['min_price_kiloan'],
            kiloanRatePerKg * _minBeratKiloan,
          );
          _biayaExpress = _parseIntPrice(settingsRow['express_fee'], 5000);
          _biayaSetrika = _parseIntPrice(settingsRow['iron_fee'], 5000);
        } else {
          _tarifMinimumKiloan = kiloanRatePerKg * _minBeratKiloan;
        }

        if (satuanData.isNotEmpty) {
          final Map<dynamic, int> loadedSatuan = {};
          for (final row in satuanData) {
            final name = (row['name'] ?? '').toString().trim();
            final price = _parseIntPrice(row['price'], 0);
            if (name.isNotEmpty) {
              loadedSatuan[name] = price;
            }
          }
          if (loadedSatuan.isNotEmpty) {
            _hargaSatuan = loadedSatuan;
            if (!_hargaSatuan.containsKey(_barangSatuan)) {
              _barangSatuan = _hargaSatuan.keys.first.toString();
            }
          }
        }

        if (sizesData.isNotEmpty) {
          final bedCoverList = [];
          final bonekaList = [];

          for (final row in sizesData) {
            final cat =
                (row['category'] ?? '').toString().trim().toLowerCase();
            final sizeName = (row['size_name'] ?? '').toString().trim();
            final price = _parseIntPrice(row['price'], 0);
            if (sizeName.isEmpty) continue;

            if (cat == 'bedcover') {
              bedCoverList.add({'size': sizeName, 'price': price});
            } else if (cat == 'boneka') {
              bonekaList.add({'size': sizeName, 'price': price});
            }
          }

          if (bedCoverList.isNotEmpty) _bedCoverOptions = bedCoverList;
          if (bonekaList.isNotEmpty) _bonekaOptions = bonekaList;
        }

        if (addonsData.isNotEmpty) {
          final deterjenList = [];
          final pewangiList = [];

          for (final row in addonsData) {
            final category =
                (row['category'] ?? '').toString().trim().toLowerCase();
            final name = (row['name'] ?? '').toString().trim();
            final unitPrice = _parseIntPrice(row['price'], -1);

            if (name.isEmpty) continue;

            if (category == 'deterjen') {
              final paketPrice =
                  unitPrice >= 0 ? unitPrice * 2 : _hargaPaketDeterjen;
              deterjenList.add({
                'name': name,
                'price': paketPrice,
              });
            } else if (category == 'pewangi') {
              // Database menyimpan harga satuan 1 pcs, dikali 3 untuk takaran 1x cuci
              final paketPrice =
                  unitPrice >= 0 ? unitPrice * 3 : _hargaPaketPewangi;
              pewangiList.add({
                'name': name,
                'price': paketPrice,
              });
            }
          }

          if (deterjenList.isNotEmpty) {
            _deterjenOptions
              ..clear()
              ..addAll(deterjenList);
            if (_deterjen != 'tanpa' &&
                !_deterjenOptions.any((item) => item['name'] == _deterjen)) {
              _deterjen = 'tanpa';
            }
          }

          if (pewangiList.isNotEmpty) {
            _pewangiOptions
              ..clear()
              ..addAll(pewangiList);
            if (_pewangi != 'tanpa' &&
                !_pewangiOptions.any((item) => item['name'] == _pewangi)) {
              _pewangi = 'tanpa';
            }
          }
        }

        _isLoadingOptions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingOptions = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal memuat opsi layanan terbaru: $e',
            style: GoogleFonts.poppins(fontSize: 11.5),
          ),
        ),
      );
    }
  }

  int _getAddonPrice(List<dynamic> list, String name, int fallback) {
    for (final item in list) {
      if (item['name'] == name) {
        return _parseIntPrice(item['price'], fallback);
      }
    }
    return fallback;
  }

  String _formatBadge(int price) {
    if (price <= 0) return 'Gratis';
    if (price % 1000 == 0) {
      return '+Rp${price ~/ 1000}rb';
    }
    return '+${_rupiah(price)}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isInit) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is String && args.isNotEmpty) {
        _selectedService = args;
        // Atur jenis pengerjaan otomatis sesuai karakter masing-masing layanan
        if (_selectedService == 'Boneka' || _selectedService == 'Bed Cover') {
          _pengerjaan = 'Cuci saja';
        } else if (_selectedService == 'Laundry Satuan') {
          _pengerjaan = 'Cuci + Setrika & Packing Spesial';
        } else {
          _pengerjaan = 'Cuci + Setrika';
        }
      }
      _isInit = false;
    }
  }

  @override
  void dispose() {
    UserProfileStore.instance.removeListener(_handleProfileStoreChanged);
    _alamatPengantaran.dispose();
    _alamatPenjemputan.dispose();
    _alamatPengiriman.dispose();
    _catatan.dispose();
    super.dispose();
  }

  bool get _isAntarSendiri => _metode == 'Antar Sendiri';
  bool get _isKirimKurir => _pengiriman == 'Diantar Kurir';
  bool get _isBoneka => _selectedService == 'Boneka';
  bool get _isSatuan => _selectedService == 'Laundry Satuan';
  bool get _isBedCover => _selectedService == 'Bed Cover';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFD),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD6EFFB),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF1B4E6C), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Buat Pesanan',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4E6C),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoadingOptions) ...[
              const LinearProgressIndicator(
                color: Color(0xFF338CA8),
                backgroundColor: Color(0xFFD6EFFB),
              ),
              const SizedBox(height: 12),
            ],

            // ================= Banner Layanan Yang Dipilih dari Homepage =================
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE8F6FC), Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF338CA8), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1B4E6C).withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF338CA8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isBoneka
                          ? Icons.smart_toy_outlined
                          : _isSatuan
                              ? Icons.checkroom_rounded
                              : _isBedCover
                                  ? Icons.bed_rounded
                                  : Icons.scale_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Layanan yang Dipilih:',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          _selectedService,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1B4E6C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ================= Sub-Kategori Satuan (Hanya Tampil Jika Satuan) =================
            if (_isSatuan) ...[
              const SizedBox(height: 16),
              _buildSectionHeader(
                'Pilih Jenis Pakaian Satuan',
                'Pilih item yang ingin dicuci (tarif per pcs)',
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF338CA8)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _hargaSatuan.keys.map((rawItem) {
                    final item = rawItem.toString();
                    final isPicked = _barangSatuan == item;
                    return ChoiceChip(
                      label: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight:
                                  isPicked ? FontWeight.w600 : FontWeight.w400,
                              color: isPicked
                                  ? Colors.white
                                  : const Color(0xFF28546A),
                            ),
                          ),
                          Text(
                            _rupiah(_hargaSatuan[rawItem] ?? 15000),
                            style: GoogleFonts.poppins(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: isPicked
                                  ? Colors.white70
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      selected: isPicked,
                      selectedColor: const Color(0xFF338CA8),
                      backgroundColor: const Color(0xFFF0F7FA),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _barangSatuan = item);
                        }
                      },
                    );
                  }).toList(),
                ),
              ),
            ],

            // ================= Info Tarif Bed Cover & Boneka (Read-Only) =================
            if (_isBedCover || _isBoneka) ...[
              const SizedBox(height: 18),
              _buildSectionHeader(
                _isBedCover
                    ? 'Informasi Tarif Bed Cover'
                    : 'Informasi Tarif Boneka',
                'Daftar referensi harga berdasarkan ukuran (tidak dapat dipilih)',
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: (_isBedCover ? _bedCoverOptions : _bonekaOptions)
                          .asMap()
                          .entries
                          .map((entry) {
                        final idx = entry.key;
                        final item = entry.value;
                        final listLength = (_isBedCover
                                ? _bedCoverOptions
                                : _bonekaOptions)
                            .length;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: idx < listLength - 1 ? 8 : 0,
                            ),
                            child: _buildPriceInfoCard(
                              item['size'].toString(),
                              _rupiah(_parseIntPrice(item['price'], 0)),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Color(0xFF0369A1),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Catatan: Kategori ukuran (Kecil / Sedang / Besar) akan dicek dan ditentukan langsung oleh admin. Total tagihan akan dikonfirmasi segera.',
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                color: const Color(0xFF0C4A6E),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // ================= 1. Kecepatan Layanan =================
            _buildSectionHeader(
                'Kecepatan Pengerjaan', 'Pilih durasi pengerjaan'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildSelectCard(
                    title: 'Reguler',
                    tagText: 'Standar (2-3 Hari)',
                    desc: 'Tarif normal hemat',
                    isSelected: _kecepatan == 'Reguler',
                    onTap: () => setState(() => _kecepatan = 'Reguler'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildSelectCard(
                    title: 'Express',
                    tagText: 'Kilat (24 Jam)',
                    desc: _biayaExpress > 0 ? '+${_rupiah(_biayaExpress)}' : 'Gratis',
                    isSelected: _kecepatan == 'Express',
                    onTap: () => setState(() => _kecepatan = 'Express'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ================= 2. Jenis Pengerjaan =================
            _buildSectionHeader(
              'Jenis Pengerjaan',
              _isBoneka
                  ? 'Cuci Saja untuk Boneka'
                  : _isBedCover
                      ? 'Cuci & Pengeringan Maksimal untuk Bed Cover'
                      : _isSatuan
                          ? 'Otomatis termasuk Setrika Uap & Packing Spesial'
                          : 'Pilih perlakuan cucian',
            ),
            const SizedBox(height: 10),

            if (_isBoneka) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        color: Color(0xFFB45309), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Untuk item boneka, hanya berlaku "Cuci saja" demi menjaga tekstur bulu dan busa (tidak dapat disetrika).',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFF92400E),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_isBedCover) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline,
                        color: Color(0xFFB45309), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Untuk bed cover, berlaku "Cuci saja" (dikeringkan maksimal & dilipat rapi dalam kemasan khusus) agar isian dakron tetap mengembang dan tidak rusak terkena panas setrika.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: const Color(0xFF92400E),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_isSatuan) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F6FC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF338CA8)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        color: Color(0xFF1B4E6C), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Termasuk Cuci + Setrika & Packing Spesial',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: const Color(0xFF1B4E6C),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Setiap pakaian satuan otomatis disetrika rapi dengan perawatan khusus dan dikemas menggunakan hanger / plastik pelindung spesial agar tetap rapi.',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              color: const Color(0xFF28546A),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Khusus Laundry Kiloan: Bisa pilih Cuci Saja atau Cuci + Setrika
              Row(
                children: [
                  Expanded(
                    child: _buildSelectCard(
                      title: 'Cuci Saja',
                      tagText: 'Kering Bersih',
                      desc: 'Tanpa setrika',
                      isSelected: _pengerjaan == 'Cuci saja',
                      onTap: () => setState(() => _pengerjaan = 'Cuci saja'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildSelectCard(
                      title: 'Cuci + Setrika',
                      tagText: 'Rapi & Wangi',
                      desc: _biayaSetrika > 0
                          ? '+${_rupiah(_biayaSetrika)}'
                          : 'Gratis',
                      isSelected: _pengerjaan == 'Cuci + Setrika',
                      onTap: () =>
                          setState(() => _pengerjaan = 'Cuci + Setrika'),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 24),

            // ================= 3. Deterjen & Pewangi =================
            _buildSectionHeader('Deterjen & Pewangi Khusus',
                'Pilih tambahan deterjen (2 saset) atau pewangi (3 saset)'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6EFFB)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF28546A).withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Deterjen (2 saset = Rp2.000)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilihan Deterjen',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1B4E6C),
                              ),
                            ),
                            Text(
                              'Dapat 2 saset / cuci',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            ..._deterjenOptions.map((item) {
                              final name = item['name'].toString();
                              final price = _parseIntPrice(
                                  item['price'], _hargaPaketDeterjen);
                              return _buildRadioItem(
                                label: name,
                                badge: _formatBadge(price),
                                value: name,
                                groupValue: _deterjen,
                                onChanged: (val) =>
                                    setState(() => _deterjen = val!),
                              );
                            }),
                            _buildRadioItem(
                              label: 'Standar / Bawa Sendiri',
                              value: 'tanpa',
                              groupValue: _deterjen,
                              onChanged: (val) =>
                                  setState(() => _deterjen = val!),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Pewangi (3 saset = Rp3.000)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilihan Pewangi',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1B4E6C),
                              ),
                            ),
                            Text(
                              'Dapat 3 saset / bilas',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            ..._pewangiOptions.map((item) {
                              final name = item['name'].toString();
                              final price = _parseIntPrice(
                                  item['price'], _hargaPaketPewangi);
                              return _buildRadioItem(
                                label: name,
                                badge: _formatBadge(price),
                                value: name,
                                groupValue: _pewangi,
                                onChanged: (val) =>
                                    setState(() => _pewangi = val!),
                              );
                            }),
                            _buildRadioItem(
                              label: 'Standar / Bawa Sendiri',
                              value: 'tanpa',
                              groupValue: _pewangi,
                              onChanged: (val) =>
                                  setState(() => _pewangi = val!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Color(0xFF0369A1),
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Catatan Takaran: Setiap pilihan deterjen sudah termasuk 2 saset dan setiap pilihan pewangi sudah termasuk 3 saset untuk 1x proses pencucian agar bersih dan wangi maksimal.',
                            style: GoogleFonts.poppins(
                              fontSize: 10.2,
                              color: const Color(0xFF0C4A6E),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ================= 4. Metode Penjemputan =================
            _buildSectionHeader(
                'Metode Penjemputan', 'Pilih cara cucian sampai ke outlet'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildDeliveryCard(
                    icon: Icons.storefront_rounded,
                    title: 'Antar Sendiri',
                    subtitle: 'Bawa ke outlet',
                    isSelected: _isAntarSendiri,
                    onTap: () => setState(() => _metode = 'Antar Sendiri'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDeliveryCard(
                    icon: Icons.two_wheeler_rounded,
                    title: 'Penjemputan',
                    subtitle: 'Kurir jemput ke rumah',
                    isSelected: !_isAntarSendiri,
                    onTap: () => setState(() => _metode = 'Penjemputan'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ================= 5. Jadwal Penjemputan =================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildSectionHeader(
                    'Jadwal Penjemputan', 'Tentukan jadwal kurir tiba'),
                if (_isAntarSendiri)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Nonaktif',
                      style: GoogleFonts.poppins(
                          fontSize: 10, color: Colors.grey.shade600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Opacity(
              opacity: _isAntarSendiri ? 0.45 : 1.0,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _isAntarSendiri
                          ? null
                          : () async {
                              final initialPickerDate =
                                  _selectedDate.isBefore(today)
                                      ? today
                                      : _selectedDate;
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: initialPickerDate,
                                firstDate: today,
                                lastDate: today.add(const Duration(days: 365)),
                              );
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                              }
                            },
                      child: _buildPickerBox(
                        icon: Icons.calendar_today_rounded,
                        label: 'Tanggal Jemput',
                        text: _tanggalText,
                        isDisabled: _isAntarSendiri,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: _isAntarSendiri
                          ? null
                          : () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _selectedTime,
                              );
                              if (picked != null) {
                                setState(() => _selectedTime = picked);
                              }
                            },
                      child: _buildPickerBox(
                        icon: Icons.access_time_rounded,
                        label: 'Jam Jemput',
                        text: _jamText,
                        isDisabled: _isAntarSendiri,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // ================= 5b. Metode Pengiriman =================
            _buildSectionHeader('Metode Pengiriman',
                'Pilih cara menerima cucian yang sudah bersih'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildDeliveryCard(
                    icon: Icons.storefront_rounded,
                    title: 'Ambil Sendiri',
                    subtitle: 'Ambil di outlet',
                    isSelected: !_isKirimKurir,
                    onTap: () => setState(() => _pengiriman = 'Ambil Sendiri'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDeliveryCard(
                    icon: Icons.two_wheeler_rounded,
                    title: 'Diantar Kurir',
                    subtitle: 'Kurir antar ke rumah',
                    isSelected: _isKirimKurir,
                    onTap: () => setState(() => _pengiriman = 'Diantar Kurir'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ================= 6. Alamat Laundry =================
            _buildSectionHeader(
                'Alamat Outlet Laundry', 'Lokasi cucian diproses'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.store, color: Color(0xFF1B4E6C), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Outlet Utama Laundry Wish You Wash Here',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1B4E6C),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _alamatLaundryOutlet,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Alamat Penjemputan jika Penjemputan dipilih
            if (!_isAntarSendiri) ...[
              const SizedBox(height: 18),
              _buildSectionHeader('Alamat Anda',
                  'Kurir akan mengambil/mengantar cucian di sini'),
              const SizedBox(height: 8),
              _buildAddressInput(
                _alamatPenjemputan,
                onEdited: (val) {
                  _isPickupAddressManuallyEdited =
                      val.trim() != UserProfileStore.instance.address.trim();
                },
                onResetToDefault: () {
                  _isPickupAddressManuallyEdited = false;
                },
              ),
            ],

            const SizedBox(height: 24),

            // Alamat Pengiriman: hanya perlu diisi kalau cucian diantar sendiri
            // ke outlet tapi ingin dikirim kurir saat selesai.
            if (_isKirimKurir && _isAntarSendiri) ...[
              _buildSectionHeader('Alamat Pengiriman',
                  'Kurir akan mengantar cucian bersih ke sini'),
              const SizedBox(height: 8),
              _buildAddressInput(
                _alamatPengiriman,
                onEdited: (val) {
                  _isDeliveryAddressManuallyEdited =
                      val.trim() != UserProfileStore.instance.address.trim();
                },
                onResetToDefault: () {
                  _isDeliveryAddressManuallyEdited = false;
                },
              ),
              const SizedBox(height: 24),
            ],

            // ================= 7. Catatan =================
            _buildSectionHeader(
                'Catatan Khusus', '(Opsional) Berikan instruksi tambahan'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFCBD5E1)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextField(
                controller: _catatan,
                maxLines: 3,
                style: GoogleFonts.poppins(fontSize: 12),
                decoration: const InputDecoration(
                  hintText:
                      'Contoh: Pakaian putih dipisah / jahitan boneka rapuh.',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(12),
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Tombol Lanjutkan
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _goToConfirmation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF338CA8),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Lanjutkan ke Konfirmasi',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // --- Perhitungan & Konfirmasi ---

  static const List<String> _namaBulan = [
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

  String get _tanggalText =>
      '${_selectedDate.day} ${_namaBulan[_selectedDate.month - 1]} ${_selectedDate.year}';

  String get _jamText =>
      '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')} WIB';

  String _rupiah(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp$buf';
  }

  void _goToConfirmation() {
    if (!_isAntarSendiri && _alamatPenjemputan.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            'Mohon isi alamat terlebih dahulu!',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
        ),
      );
      return;
    }

    if (_isAntarSendiri &&
        _isKirimKurir &&
        _alamatPengiriman.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text(
            'Mohon isi alamat pengiriman terlebih dahulu!',
            style: GoogleFonts.poppins(fontSize: 12),
          ),
        ),
      );
      return;
    }

    final biaya = [];
    var subtotal = 0;

    void tambah(String label, int nilai) {
      biaya.add(CostItem(label, _rupiah(nilai)));
      subtotal += nilai;
    }

    String labelLayanan = _selectedService;
    if (_selectedService == 'Laundry Kiloan') {
      tambah(
        'Tarif minimum kiloan (${_minBeratKiloan}kg)',
        _tarifMinimumKiloan,
      );
    } else if (_isSatuan) {
      labelLayanan = 'Satuan: $_barangSatuan';
      final hargaItem = _hargaSatuan[_barangSatuan] ?? 15000;
      tambah('Satuan ($_barangSatuan) + Setrika & Packing Spesial', hargaItem);
    } else {
      biaya.add(CostItem(_selectedService, 'Dihitung admin'));
    }

    if (_kecepatan == 'Express') tambah('Layanan Express', _biayaExpress);

    // Biaya tambahan setrika hanya berlaku untuk Laundry Kiloan
    // (Satuan sudah include setrika + packing spesial; Boneka & Bed Cover Cuci Saja)
    if (_selectedService == 'Laundry Kiloan' && _pengerjaan == 'Cuci + Setrika') {
      tambah('Layanan Cuci + Setrika', _biayaSetrika);
    }

    if (_deterjen != 'tanpa') {
      tambah(
        'Deterjen ($_deterjen - 2 saset)',
        _getAddonPrice(_deterjenOptions, _deterjen, _hargaPaketDeterjen),
      );
    }
    if (_pewangi != 'tanpa') {
      tambah(
        'Pewangi ($_pewangi - 3 saset)',
        _getAddonPrice(_pewangiOptions, _pewangi, _hargaPaketPewangi),
      );
    }

    var finalAlamat = _isAntarSendiri
        ? 'Antar ke outlet: $_alamatLaundryOutlet'
        : _alamatPenjemputan.text.trim();
    if (_isAntarSendiri && _isKirimKurir) {
      finalAlamat += '\nKirim ke: ${_alamatPengiriman.text.trim()}';
    }

    final finalJadwal = _isAntarSendiri
        ? 'Pelanggan antar langsung ke outlet'
        : '$_tanggalText, $_jamText';

    final hasFixedEstimate = _selectedService == 'Laundry Kiloan' || _isSatuan;
    final resolvedServiceId = _serviceIds[_selectedService];

    Navigator.pushNamed(
      context,
      '/order-confirmation',
      arguments: OrderSummary(
        serviceId: resolvedServiceId,
        jenisLaundry: labelLayanan,
        kecepatan: _kecepatan,
        pengerjaan: _pengerjaan,
        deterjen: _deterjen == 'tanpa'
            ? 'Standar / Bawa Sendiri'
            : '$_deterjen (2 saset)',
        pewangi: _pewangi == 'tanpa'
            ? 'Standar / Bawa Sendiri'
            : '$_pewangi (3 saset)',
        metode: 'Jemput: $_metode • Kirim: $_pengiriman',
        pickupMethod: _metode,
        deliveryMethod: _pengiriman,
        jadwal: finalJadwal,
        alamat: finalAlamat,
        catatan: _catatan.text.trim(),
        weightOrQty: _selectedService == 'Laundry Kiloan' ? _minBeratKiloan : 1,
        estimatedTotal: hasFixedEstimate ? subtotal : 0,
        biaya: List.castFrom(biaya),
        subtotal:
            hasFixedEstimate ? _rupiah(subtotal) : 'Menunggu Review Admin',
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildPriceInfoCard(String sizeLabel, String priceText) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            sizeLabel,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1B4E6C),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            priceText,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF338CA8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressInput(
    TextEditingController controller, {
    required ValueChanged<String> onEdited,
    required VoidCallback onResetToDefault,
  }) {
    final alamatUtama = UserProfileStore.instance.address.trim();
    final isChanged =
        alamatUtama.isNotEmpty && controller.text.trim() != alamatUtama;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF338CA8)),
          ),
          child: TextField(
            controller: controller,
            minLines: 1,
            maxLines: 3,
            onChanged: (val) {
              onEdited(val);
              setState(() {});
            },
            style: GoogleFonts.poppins(fontSize: 12.5),
            decoration: const InputDecoration(
              hintText: 'Masukkan alamat lengkap & patokan rumah...',
              prefixIcon: Icon(
                Icons.home_work_outlined,
                color: Color(0xFF338CA8),
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (isChanged)
          GestureDetector(
            onTap: () {
              onResetToDefault();
              setState(() => controller.text = alamatUtama);
            },
            child: Text(
              'Gunakan alamat utama',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF338CA8),
              ),
            ),
          )
        else
          Text(
            alamatUtama.isEmpty
                ? 'Alamat di profil belum diatur. Silakan isi alamat di bawah.'
                : 'Terisi otomatis dari alamat utama di profil. Bisa diubah untuk pesanan ini.',
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              color: const Color(0xFF64748B),
            ),
          ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4E6C),
          ),
        ),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectCard({
    required String title,
    required String tagText,
    required String desc,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F6FC) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF338CA8) : const Color(0xFFCBD5E1),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1B4E6C),
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_off_rounded,
                  color: isSelected
                      ? const Color(0xFF338CA8)
                      : const Color(0xFF94A3B8),
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD6EFFB),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                tagText,
                style: GoogleFonts.poppins(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1B4E6C),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              style: GoogleFonts.poppins(
                  fontSize: 10, color: const Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadioItem({
    required String label,
    String? badge,
    required String value,
    required String groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final bool isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected
                  ? const Color(0xFF338CA8)
                  : const Color(0xFF94A3B8),
              size: 17,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        color: isSelected
                            ? const Color(0xFF1B4E6C)
                            : const Color(0xFF475569),
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badge,
                        style: GoogleFonts.poppins(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF166534),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F6FC) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF338CA8) : const Color(0xFFCBD5E1),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? const Color(0xFF338CA8)
                  : const Color(0xFF64748B),
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1B4E6C),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 9.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected
                  ? const Color(0xFF338CA8)
                  : const Color(0xFF94A3B8),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerBox({
    required IconData icon,
    required String label,
    required String text,
    bool isDisabled = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDisabled ? const Color(0xFFF1F5F9) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDisabled ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                icon,
                color: isDisabled
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF338CA8),
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  text,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDisabled
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}