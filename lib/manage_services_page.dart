import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ManageServicesPage extends StatefulWidget {
  const ManageServicesPage({super.key});

  @override
  State<ManageServicesPage> createState() => _ManageServicesPageState();
}

class _ManageServicesPageState extends State<ManageServicesPage> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  bool _isSaving = false;

  String? _kiloanId;
  String? _satuanId;
  String? _bedCoverId;
  String? _bonekaId;

  final TextEditingController _kiloanController =
      TextEditingController(text: '3.000');
  final TextEditingController _satuanStartController =
      TextEditingController(text: '15.000');
  final TextEditingController _bedCoverController =
      TextEditingController(text: '20.000');
  final TextEditingController _bonekaController =
      TextEditingController(text: '15.000');

  List _satuanItems = [];
  List _bedCoverSizes = [];
  List _bonekaSizes = [];

  final TextEditingController _tarifMinKiloanController =
      TextEditingController(text: '21.000');
  final TextEditingController _minBeratKiloanController =
      TextEditingController(text: '7');
  final TextEditingController _expressController =
      TextEditingController(text: '5.000');
  final TextEditingController _setrikaController =
      TextEditingController(text: '5.000');

  List _deterjenList = [];
  List _pewangiList = [];

  bool _isSatuanExpanded = false;
  bool _isBedCoverExpanded = false;
  bool _isBonekaExpanded = false;

  @override
  void initState() {
    super.initState();
    _kiloanController.addListener(_syncMinKiloanEstimate);
    _minBeratKiloanController.addListener(_syncMinKiloanEstimate);
    _loadAllData();
  }

  void _syncMinKiloanEstimate() {
    if (!mounted) return;
    final rate = _parsePriceToInt(_kiloanController.text, fallback: 0);
    final minKg = _parsePriceToInt(_minBeratKiloanController.text, fallback: 0);
    if (rate > 0 && minKg > 0) {
      final autoMinTotal = _formatThousands(rate * minKg);
      if (_tarifMinKiloanController.text != autoMinTotal) {
        _tarifMinKiloanController.text = autoMinTotal;
      }
    }
    setState(() {});
  }

  String _formatThousands(dynamic value) {
    final int numVal = int.tryParse(value.toString()) ?? 0;
    return numVal.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  int _parsePriceToInt(String formatted, {int fallback = 0}) {
    final digitsOnly = formatted.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digitsOnly) ?? fallback;
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final servicesData =
          await _supabase.from('services').select('id, name, price');
      final satuanRaw = await _supabase
          .from('satuan_items')
          .select('id, name, price')
          .order('name', ascending: true);
      final addonsData = await _supabase
          .from('addons')
          .select('id, category, name, price, is_available')
          .order('name', ascending: true);
      final sizesData = await _supabase
          .from('service_sizes')
          .select('id, category, size_name, price, sort_order')
          .order('sort_order', ascending: true);
      final settingsRow = await _supabase
          .from('service_settings')
          .select()
          .eq('id', 1)
          .maybeSingle();

      if (!mounted) return;

      for (final row in servicesData) {
        final name = (row['name'] ?? '').toString().toLowerCase();
        final id = row['id'].toString();
        final formattedPrice = _formatThousands(row['price']);

        if (name.contains('kiloan')) {
          _kiloanId = id;
          _kiloanController.text = formattedPrice;
        } else if (name.contains('satuan')) {
          _satuanId = id;
          _satuanStartController.text = formattedPrice;
        } else if (name.contains('bed cover') || name.contains('bedcover')) {
          _bedCoverId = id;
          _bedCoverController.text = formattedPrice;
        } else if (name.contains('boneka')) {
          _bonekaId = id;
          _bonekaController.text = formattedPrice;
        }
      }

      final satuanData = satuanRaw.map((row) {
        return {
          'id': row['id'].toString(),
          'name': (row['name'] ?? '').toString(),
          'price': _formatThousands(row['price']),
        };
      }).toList();

      final List deterjen = [];
      final List pewangi = [];

      for (final row in addonsData) {
        final category = (row['category'] ?? '').toString().toLowerCase();
        final mappedItem = <String, dynamic>{
          'id': row['id'].toString(),
          'name': (row['name'] ?? '').toString(),
          'price': _formatThousands(row['price']),
          'isAvailable': row['is_available'] == true,
        };
        if (category == 'deterjen') {
          deterjen.add(mappedItem);
        } else if (category == 'pewangi') {
          pewangi.add(mappedItem);
        }
      }

      final List bedCoverSizes = [];
      final List bonekaSizes = [];

      for (final row in sizesData) {
        final cat = (row['category'] ?? '').toString().toLowerCase();
        final mappedSize = <String, dynamic>{
          'id': row['id'].toString(),
          'name': (row['size_name'] ?? '').toString(),
          'price': _formatThousands(row['price']),
        };
        if (cat == 'bedcover') {
          bedCoverSizes.add(mappedSize);
        } else if (cat == 'boneka') {
          bonekaSizes.add(mappedSize);
        }
      }

      if (settingsRow != null) {
        _minBeratKiloanController.text =
            (settingsRow['min_weight_kiloan'] ?? 7).toString();
        _tarifMinKiloanController.text =
            _formatThousands(settingsRow['min_price_kiloan'] ?? 21000);
        _expressController.text =
            _formatThousands(settingsRow['express_fee'] ?? 5000);
        _setrikaController.text =
            _formatThousands(settingsRow['iron_fee'] ?? 5000);
      }

      setState(() {
        _satuanItems = satuanData;
        _deterjenList = deterjen;
        _pewangiList = pewangi;
        _bedCoverSizes = bedCoverSizes;
        _bonekaSizes = bonekaSizes;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showSnackBar('Gagal memuat data layanan: $e', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isError ? const Color(0xFFEF4444) : const Color(0xFF1B4E6C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          message,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _kiloanController.removeListener(_syncMinKiloanEstimate);
    _minBeratKiloanController.removeListener(_syncMinKiloanEstimate);
    _kiloanController.dispose();
    _satuanStartController.dispose();
    _bedCoverController.dispose();
    _bonekaController.dispose();
    _tarifMinKiloanController.dispose();
    _minBeratKiloanController.dispose();
    _expressController.dispose();
    _setrikaController.dispose();
    super.dispose();
  }

  void _confirmDelete({
    required String itemName,
    required String categoryLabel,
    required Future<void> Function() onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFEF4444),
              size: 24,
            ),
            const SizedBox(width: 8),
            Text(
              'Konfirmasi Hapus',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1B4E6C),
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "$itemName" dari daftar $categoryLabel?',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await onConfirm();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Ya, Hapus',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSizeItemDialog({
    required String category,
    int? editIndex,
  }) {
    final bool isBedCover = category == 'bedcover';
    final targetList = isBedCover ? _bedCoverSizes : _bonekaSizes;
    final bool isEdit = editIndex != null;

    final nameController = TextEditingController(
      text: isEdit ? targetList[editIndex]['name'] : '',
    );
    final priceController = TextEditingController(
      text: isEdit
          ? targetList[editIndex]['price']
          : (isBedCover ? '20.000' : '15.000'),
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isEdit
              ? 'Edit Ukuran ${isBedCover ? "Bed Cover" : "Boneka"}'
              : 'Tambah Ukuran ${isBedCover ? "Bed Cover" : "Boneka"}',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4E6C),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nama Ukuran',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Contoh: Kecil / Sedang / Besar / Jumbo',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF94A3B8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tarif Ukuran (Rp / pcs)',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final sizeName = nameController.text.trim();
              final int priceInt =
                  _parsePriceToInt(priceController.text, fallback: 20000);
              final formattedPrice = _formatThousands(priceInt);

              if (sizeName.isEmpty) return;
              Navigator.pop(dialogContext);

              try {
                if (isEdit) {
                  final id = targetList[editIndex]['id'];
                  await _supabase.from('service_sizes').update({
                    'size_name': sizeName,
                    'price': priceInt,
                  }).eq('id', id);

                  if (!mounted) return;
                  setState(() {
                    targetList[editIndex]['name'] = sizeName;
                    targetList[editIndex]['price'] = formattedPrice;
                  });
                  _showSnackBar('Ukuran "$sizeName" berhasil diperbarui');
                } else {
                  final inserted = await _supabase
                      .from('service_sizes')
                      .insert({
                        'category': category,
                        'size_name': sizeName,
                        'price': priceInt,
                        'sort_order': targetList.length + 1,
                      })
                      .select()
                      .single();

                  if (!mounted) return;
                  setState(() {
                    targetList.add({
                      'id': inserted['id'].toString(),
                      'name': sizeName,
                      'price': formattedPrice,
                    });
                  });
                  _showSnackBar('Ukuran "$sizeName" berhasil ditambahkan');
                }
              } catch (e) {
                _showSnackBar('Gagal menyimpan ukuran: $e', isError: true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF338CA8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isEdit ? 'Simpan' : 'Tambah',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSatuanItemDialog({int? editIndex}) {
    final bool isEdit = editIndex != null;
    final nameController = TextEditingController(
      text: isEdit ? _satuanItems[editIndex]['name'] : '',
    );
    final priceController = TextEditingController(
      text: isEdit ? _satuanItems[editIndex]['price'] : '20.000',
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isEdit ? 'Edit Item Satuan' : 'Tambah Item Satuan',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4E6C),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nama Jenis Pakaian',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Contoh: Hoodie / Jaket',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF94A3B8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tarif Mulai Dari (Rp / pcs)',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final int priceInt =
                  _parsePriceToInt(priceController.text, fallback: 15000);
              final formattedPrice = _formatThousands(priceInt);

              if (name.isEmpty) return;
              Navigator.pop(dialogContext);

              try {
                if (isEdit) {
                  final id = _satuanItems[editIndex]['id'];
                  await _supabase.from('satuan_items').update({
                    'name': name,
                    'price': priceInt,
                  }).eq('id', id);

                  if (!mounted) return;
                  setState(() {
                    _satuanItems[editIndex]['name'] = name;
                    _satuanItems[editIndex]['price'] = formattedPrice;
                  });
                  _showSnackBar('Item "$name" berhasil diperbarui');
                } else {
                  final inserted = await _supabase
                      .from('satuan_items')
                      .insert({
                        'name': name,
                        'price': priceInt,
                      })
                      .select()
                      .single();

                  if (!mounted) return;
                  setState(() {
                    _satuanItems.add({
                      'id': inserted['id'].toString(),
                      'name': name,
                      'price': formattedPrice,
                    });
                  });
                  _showSnackBar('Item "$name" berhasil ditambahkan');
                }
              } catch (e) {
                _showSnackBar('Gagal menyimpan item satuan: $e', isError: true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF338CA8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isEdit ? 'Simpan' : 'Tambah',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showVariantDialog({
    required bool isDeterjen,
    int? editIndex,
  }) {
    final bool isEdit = editIndex != null;
    final targetList = isDeterjen ? _deterjenList : _pewangiList;
    final String categoryValue = isDeterjen ? 'deterjen' : 'pewangi';

    final nameController = TextEditingController(
      text: isEdit ? targetList[editIndex]['name'] : '',
    );
    final priceController = TextEditingController(
      text: isEdit ? targetList[editIndex]['price'] : '1.000',
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isEdit
              ? (isDeterjen ? 'Edit Varian Deterjen' : 'Edit Varian Pewangi')
              : (isDeterjen
                  ? 'Tambah Varian Deterjen'
                  : 'Tambah Varian Pewangi'),
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4E6C),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isDeterjen
                  ? 'Nama Merk / Varian Deterjen'
                  : 'Nama Merk / Aroma Pewangi',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                hintText: isDeterjen
                    ? 'Contoh: Daia Softener'
                    : 'Contoh: Downy Ocean Fresh',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF94A3B8),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Harga Satuan per 1 pcs (Rp)',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final int priceInt =
                  _parsePriceToInt(priceController.text, fallback: 1000);
              final formattedPrice = _formatThousands(priceInt);

              if (name.isEmpty) return;
              Navigator.pop(dialogContext);

              try {
                if (isEdit) {
                  final id = targetList[editIndex]['id'];
                  await _supabase.from('addons').update({
                    'name': name,
                    'price': priceInt,
                  }).eq('id', id);

                  if (!mounted) return;
                  setState(() {
                    targetList[editIndex]['name'] = name;
                    targetList[editIndex]['price'] = formattedPrice;
                  });
                  _showSnackBar('Varian "$name" berhasil diperbarui');
                } else {
                  final inserted = await _supabase
                      .from('addons')
                      .insert({
                        'category': categoryValue,
                        'name': name,
                        'price': priceInt,
                        'is_available': true,
                      })
                      .select()
                      .single();

                  if (!mounted) return;
                  setState(() {
                    targetList.add({
                      'id': inserted['id'].toString(),
                      'name': name,
                      'price': formattedPrice,
                      'isAvailable': true,
                    });
                  });
                  _showSnackBar('Varian "$name" berhasil ditambahkan');
                }
              } catch (e) {
                _showSnackBar('Gagal menyimpan varian: $e', isError: true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF338CA8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isEdit ? 'Simpan' : 'Tambah',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveChanges() async {
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    try {
      final int kiloanRate =
          _parsePriceToInt(_kiloanController.text, fallback: 3000);
      final int minWeight =
          _parsePriceToInt(_minBeratKiloanController.text, fallback: 7);
      final int minPrice = _parsePriceToInt(
        _tarifMinKiloanController.text,
        fallback: kiloanRate * minWeight,
      );
      final int expressFee =
          _parsePriceToInt(_expressController.text, fallback: 5000);
      final int ironFee =
          _parsePriceToInt(_setrikaController.text, fallback: 5000);

      if (_kiloanId != null) {
        await _supabase
            .from('services')
            .update({'price': kiloanRate}).eq('id', _kiloanId!);
      }

      if (_satuanId != null) {
        await _supabase.from('services').update({
          'price':
              _parsePriceToInt(_satuanStartController.text, fallback: 15000),
        }).eq('id', _satuanId!);
      }

      if (_bedCoverId != null) {
        await _supabase.from('services').update({
          'price': _parsePriceToInt(_bedCoverController.text, fallback: 20000),
        }).eq('id', _bedCoverId!);
      }

      if (_bonekaId != null) {
        await _supabase.from('services').update({
          'price': _parsePriceToInt(_bonekaController.text, fallback: 15000),
        }).eq('id', _bonekaId!);
      }

      await _supabase.from('service_settings').upsert({
        'id': 1,
        'min_weight_kiloan': minWeight,
        'min_price_kiloan': minPrice,
        'express_fee': expressFee,
        'iron_fee': ironFee,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSnackBar('Tarif layanan & pengaturan tambahan berhasil disimpan');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSnackBar('Gagal menyimpan perubahan tarif: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int jumlahItemSatuan = _satuanItems.length;
    final int jumlahBedCoverSizes = _bedCoverSizes.length;
    final int jumlahBonekaSizes = _bonekaSizes.length;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            color: const Color(0xFF338CA8),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    color: const Color(0xFFD6EFFB),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_ios_new,
                                  color: Color(0xFF1B4E6C),
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Halo,',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        color: const Color(0xFF1B4E6C),
                                      ),
                                    ),
                                    Text(
                                      'Kelola Layanan',
                                      style: GoogleFonts.poppins(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF1B4E6C),
                                      ),
                                    ),
                                    Text(
                                      'Kelola tarif, stok varian, dan ukuran layanan',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: const Color(0xFF2E637E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  '/admin-notification',
                                );
                              },
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.notifications_none_rounded,
                                      color: Color(0xFF1B4E6C),
                                      size: 22,
                                    ),
                                  ),
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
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
                                onTap: () => Navigator.pushReplacementNamed(
                                    context, '/admin-profile'),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF1F3A6E),
                                        Color(0xFF338CA8),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF1B4E6C)
                                            .withValues(alpha: 0.16),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.support_agent_rounded,
                                    color: Colors.white,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF338CA8),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Atur Tarif Layanan',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1B4E6C),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                _buildServiceRateRow(
                                  icon: Icons.shopping_basket_rounded,
                                  title: 'Laundry Kiloan',
                                  subtitle: 'Tarif dasar per kg',
                                  controller: _kiloanController,
                                  unit: 'Rp / kg',
                                ),
                                const Divider(
                                    height: 22, color: Color(0xFFF1F5F9)),
                                _buildServiceRateRow(
                                  icon: Icons.checkroom_rounded,
                                  title: 'Laundry Satuan',
                                  subtitle:
                                      'Start from ($jumlahItemSatuan jenis item)',
                                  controller: _satuanStartController,
                                  unit: 'Rp / pcs',
                                ),
                                _buildExpandToggleButton(
                                  isExpanded: _isSatuanExpanded,
                                  collapsedText:
                                      'Kelola Item Satuan ($jumlahItemSatuan)',
                                  expandedText:
                                      'Sembunyikan Rincian Item Satuan',
                                  onPressed: () {
                                    setState(() {
                                      _isSatuanExpanded = !_isSatuanExpanded;
                                    });
                                  },
                                ),
                                if (_isSatuanExpanded)
                                  _buildSubItemsPanel(
                                    headerTitle: 'Daftar Pakaian Satuan',
                                    addButtonText: 'Tambah Item',
                                    emptyText: 'Belum ada item pakaian satuan',
                                    subtitlePrefix: 'Mulai Rp ',
                                    items: _satuanItems,
                                    categoryLabel: 'Pakaian Satuan',
                                    tableName: 'satuan_items',
                                    onAdd: () => _showSatuanItemDialog(),
                                    onEdit: (idx) =>
                                        _showSatuanItemDialog(editIndex: idx),
                                  ),
                                const Divider(
                                    height: 22, color: Color(0xFFF1F5F9)),
                                _buildServiceRateRow(
                                  icon: Icons.bed_rounded,
                                  title: 'Bed Cover',
                                  subtitle:
                                      'Start from ($jumlahBedCoverSizes ukuran)',
                                  controller: _bedCoverController,
                                  unit: 'Rp / pcs',
                                ),
                                _buildExpandToggleButton(
                                  isExpanded: _isBedCoverExpanded,
                                  collapsedText:
                                      'Kelola Ukuran Bed Cover ($jumlahBedCoverSizes)',
                                  expandedText:
                                      'Sembunyikan Ukuran Bed Cover',
                                  onPressed: () {
                                    setState(() {
                                      _isBedCoverExpanded =
                                          !_isBedCoverExpanded;
                                    });
                                  },
                                ),
                                if (_isBedCoverExpanded)
                                  _buildSubItemsPanel(
                                    headerTitle: 'Daftar Ukuran Bed Cover',
                                    addButtonText: 'Tambah Ukuran',
                                    emptyText: 'Belum ada ukuran Bed Cover',
                                    subtitlePrefix: 'Tarif Rp ',
                                    items: _bedCoverSizes,
                                    categoryLabel: 'Ukuran Bed Cover',
                                    tableName: 'service_sizes',
                                    onAdd: () => _showSizeItemDialog(
                                        category: 'bedcover'),
                                    onEdit: (idx) => _showSizeItemDialog(
                                      category: 'bedcover',
                                      editIndex: idx,
                                    ),
                                  ),
                                const Divider(
                                    height: 22, color: Color(0xFFF1F5F9)),
                                _buildServiceRateRow(
                                  icon: Icons.pets_rounded,
                                  title: 'Boneka',
                                  subtitle:
                                      'Khusus Cuci Saja ($jumlahBonekaSizes ukuran)',
                                  controller: _bonekaController,
                                  unit: 'Rp / pcs',
                                ),
                                _buildExpandToggleButton(
                                  isExpanded: _isBonekaExpanded,
                                  collapsedText:
                                      'Kelola Ukuran Boneka ($jumlahBonekaSizes)',
                                  expandedText: 'Sembunyikan Ukuran Boneka',
                                  onPressed: () {
                                    setState(() {
                                      _isBonekaExpanded = !_isBonekaExpanded;
                                    });
                                  },
                                ),
                                if (_isBonekaExpanded)
                                  _buildSubItemsPanel(
                                    headerTitle: 'Daftar Ukuran Boneka',
                                    addButtonText: 'Tambah Ukuran',
                                    emptyText: 'Belum ada ukuran Boneka',
                                    subtitlePrefix: 'Tarif Rp ',
                                    items: _bonekaSizes,
                                    categoryLabel: 'Ukuran Boneka',
                                    tableName: 'service_sizes',
                                    onAdd: () =>
                                        _showSizeItemDialog(category: 'boneka'),
                                    onEdit: (idx) => _showSizeItemDialog(
                                      category: 'boneka',
                                      editIndex: idx,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Varian Deterjen & Pewangi',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1B4E6C),
                                ),
                              ),
                              Text(
                                'Edit, Stok & Hapus',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildVariantCard(
                            title: 'Pilihan Deterjen',
                            categoryLabel: 'Varian Deterjen',
                            icon: Icons.cleaning_services_rounded,
                            items: _deterjenList,
                            onAddPressed: () =>
                                _showVariantDialog(isDeterjen: true),
                            onEditPressed: (index) => _showVariantDialog(
                              isDeterjen: true,
                              editIndex: index,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildVariantCard(
                            title: 'Pilihan Pewangi',
                            categoryLabel: 'Varian Pewangi',
                            icon: Icons.local_florist_rounded,
                            items: _pewangiList,
                            onAddPressed: () =>
                                _showVariantDialog(isDeterjen: false),
                            onEditPressed: (index) => _showVariantDialog(
                              isDeterjen: false,
                              editIndex: index,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Pengaturan Tambahan',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1B4E6C),
                                ),
                              ),
                              Text(
                                'Opsi & Tambahan',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                _buildAdditionalSettingRow(
                                  title: 'Minimum Berat Kiloan',
                                  subtitle: 'Batas minimal order kiloan',
                                  controller: _minBeratKiloanController,
                                  unit: 'Kg',
                                ),
                                const SizedBox(height: 12),
                                _buildAdditionalSettingRow(
                                  title: 'Tarif Minimum Kiloan',
                                  subtitle:
                                      'Paket minimum (${_minBeratKiloanController.text} kg)',
                                  controller: _tarifMinKiloanController,
                                  unit: 'Rp',
                                ),
                                const Divider(
                                    height: 22, color: Color(0xFFF1F5F9)),
                                _buildAdditionalSettingRow(
                                  title: 'Layanan Express (24 Jam)',
                                  subtitle: 'Biaya tambahan kilat',
                                  controller: _expressController,
                                  unit: 'Rp',
                                ),
                                const SizedBox(height: 12),
                                _buildAdditionalSettingRow(
                                  title: 'Layanan Cuci + Setrika',
                                  subtitle: 'Biaya tambahan setrika',
                                  controller: _setrikaController,
                                  unit: 'Rp',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _saveChanges,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF38BDF8),
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              child: _isSaving
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Text(
                                      'Simpan Perubahan',
                                      style: GoogleFonts.poppins(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpandToggleButton({
    required bool isExpanded,
    required String collapsedText,
    required String expandedText,
    required VoidCallback onPressed,
  }) {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(
          isExpanded
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          size: 18,
          color: const Color(0xFF338CA8),
        ),
        label: Text(
          isExpanded ? expandedText : collapsedText,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF338CA8),
          ),
        ),
      ),
    );
  }

  Widget _buildSubItemsPanel({
    required String headerTitle,
    required String addButtonText,
    required String emptyText,
    required String subtitlePrefix,
    required List items,
    required String categoryLabel,
    required String tableName,
    required VoidCallback onAdd,
    required Function(int) onEdit,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                headerTitle,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1B4E6C),
                ),
              ),
              TextButton.icon(
                onPressed: onAdd,
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFD6EFFB),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(
                  Icons.add_rounded,
                  size: 15,
                  color: Color(0xFF1B4E6C),
                ),
                label: Text(
                  addButtonText,
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1B4E6C),
                  ),
                ),
              ),
            ],
          ),
          const Divider(
            height: 16,
            color: Color(0xFFE2E8F0),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                emptyText,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(
                height: 14,
                color: Color(0xFFE2E8F0),
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['name'],
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            '$subtitlePrefix${item['price']} / pcs',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => onEdit(index),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: Color(0xFF338CA8),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: () => _confirmDelete(
                        itemName: item['name'],
                        categoryLabel: categoryLabel,
                        onConfirm: () async {
                          try {
                            await _supabase
                                .from(tableName)
                                .delete()
                                .eq('id', item['id']);

                            if (!mounted) return;
                            setState(() {
                              items.removeAt(index);
                            });
                            _showSnackBar('"${item['name']}" berhasil dihapus');
                          } catch (e) {
                            _showSnackBar(
                              'Gagal menghapus: $e',
                              isError: true,
                            );
                          }
                        },
                      ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: Color(0xFFEF4444),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildVariantCard({
    required String title,
    required String categoryLabel,
    required IconData icon,
    required List items,
    required VoidCallback onAddPressed,
    required Function(int) onEditPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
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
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFD6EFFB),
                    child: Icon(icon, size: 17, color: const Color(0xFF1B4E6C)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1B4E6C),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: onAddPressed,
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFD6EFFB),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: Color(0xFF1B4E6C),
                ),
                label: Text(
                  'Tambah',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1B4E6C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'Belum ada varian ditambahkan',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, index) {
                final item = items[index];
                final bool isReady = item['isAvailable'] == true;

                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item['name'],
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isReady
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFF94A3B8),
                                    decoration: isReady
                                        ? TextDecoration.none
                                        : TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isReady
                                      ? const Color(0xFFDCFCE7)
                                      : const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isReady ? 'Ready' : 'Habis',
                                  style: GoogleFonts.poppins(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: isReady
                                        ? const Color(0xFF166534)
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Satuan: Rp ${item['price']} / pcs',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: isReady,
                      activeThumbColor: Colors.white,
                      activeTrackColor: const Color(0xFF338CA8),
                      onChanged: (val) async {
                        final previousVal = items[index]['isAvailable'];
                        setState(() {
                          items[index]['isAvailable'] = val;
                        });
                        try {
                          await _supabase
                              .from('addons')
                              .update({'is_available': val})
                              .eq('id', item['id']);
                        } catch (e) {
                          if (!mounted) return;
                          setState(() {
                            items[index]['isAvailable'] = previousVal;
                          });
                          _showSnackBar('Gagal memperbarui status stok: $e',
                              isError: true);
                        }
                      },
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () => onEditPressed(index),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 19,
                        color: Color(0xFF338CA8),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: () => _confirmDelete(
                        itemName: item['name'],
                        categoryLabel: categoryLabel,
                        onConfirm: () async {
                          try {
                            await _supabase
                                .from('addons')
                                .delete()
                                .eq('id', item['id']);

                            if (!mounted) return;
                            setState(() {
                              items.removeAt(index);
                            });
                            _showSnackBar('"${item['name']}" berhasil dihapus');
                          } catch (e) {
                            _showSnackBar('Gagal menghapus varian: $e',
                                isError: true);
                          }
                        },
                      ),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: Color(0xFFEF4444),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildServiceRateRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required String unit,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFD6EFFB),
          child: Icon(icon, color: const Color(0xFF1B4E6C), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1B4E6C),
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        _buildCompactPriceInput(controller: controller, unit: unit),
        const SizedBox(width: 6),
        const Icon(Icons.edit_rounded, size: 17, color: Color(0xFF1B4E6C)),
      ],
    );
  }

  Widget _buildAdditionalSettingRow({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    required String unit,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1B4E6C),
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        _buildCompactPriceInput(controller: controller, unit: unit),
      ],
    );
  }

  Widget _buildCompactPriceInput({
    required TextEditingController controller,
    required String unit,
  }) {
    return Container(
      width: 118,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1B4E6C), width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1B4E6C),
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Text(
            unit,
            style: GoogleFonts.poppins(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}