import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Penyimpan data profil pelanggan yang dipakai bersama oleh semua halaman.
/// Instance-nya satu dan hidup selama aplikasi berjalan, jadi data tidak
/// hilang saat pindah halaman.
class UserProfileStore extends ChangeNotifier {
  UserProfileStore._();

  static final UserProfileStore instance = UserProfileStore._();

  String id = '';
  String name = '';
  String phone = '';
  String email = '';
  String address = '';
  String role = 'customer';
  String avatarUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80';

  bool _isSyncing = false;

  void update({
    String? id,
    required String name,
    required String phone,
    required String email,
    required String address,
    String? role,
  }) {
    if (id != null && id.isNotEmpty) {
      this.id = id;
    }
    this.name = name.trim();
    this.phone = phone.trim();
    this.email = email.trim();
    this.address = address.trim();
    if (role != null && role.isNotEmpty) {
      this.role = role.trim();
    }
    notifyListeners();
  }

  /// Mengambil data profil terbaru dari tabel `public.users` di Supabase
  /// berdasarkan user yang sedang login (via `id` atau `email`).
  Future<void> syncFromSupabase() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final client = Supabase.instance.client;
      final authUser = client.auth.currentUser;

      Map<String, dynamic>? row;

      if (authUser?.id != null && authUser!.id.isNotEmpty) {
        final byId = await client
            .from('users')
            .select('id, name, email, phone, address, role')
            .eq('id', authUser.id)
            .maybeSingle();
        if (byId != null) {
          row = Map<String, dynamic>.from(byId);
        }
      }

      if (row == null) {
        final targetEmail = (authUser?.email ?? email).trim();
        if (targetEmail.isNotEmpty) {
          final byEmail = await client
              .from('users')
              .select('id, name, email, phone, address, role')
              .eq('email', targetEmail)
              .maybeSingle();
          if (byEmail != null) {
            row = Map<String, dynamic>.from(byEmail);
          }
        }
      }

      if (row != null) {
        final dbAddress = row['address'];
        update(
          id: (row['id'] ?? '').toString(),
          name: (row['name'] ?? name).toString(),
          phone: (row['phone'] ?? phone).toString(),
          email: (row['email'] ?? email).toString(),
          address: dbAddress == null ? '' : dbAddress.toString().trim(),
          role: (row['role'] ?? role).toString(),
        );
      }
    } catch (_) {
      // Biarkan nilai lokal tetap dipakai jika gagal mengambil dari Supabase
    } finally {
      _isSyncing = false;
    }
  }
}