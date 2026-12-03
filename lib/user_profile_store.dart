import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PresetAvatarOption {
  final String key;
  final String label;
  final String emoji;
  final Color bgColor;
  final Color ringColor;

  const PresetAvatarOption({
    required this.key,
    required this.label,
    required this.emoji,
    required this.bgColor,
    required this.ringColor,
  });
}

class UserProfileStore extends ChangeNotifier {
  UserProfileStore._();

  static final UserProfileStore instance = UserProfileStore._();

  static const String defaultAvatarUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80';

  static const List<PresetAvatarOption> presetAvatars = [
    PresetAvatarOption(
      key: 'preset:strawberry',
      label: 'Stroberi',
      emoji: '🍓',
      bgColor: Color(0xFFFFE4E6),
      ringColor: Color(0xFFF43F5E),
    ),
    PresetAvatarOption(
      key: 'preset:orange',
      label: 'Jeruk',
      emoji: '🍊',
      bgColor: Color(0xFFFFEDD5),
      ringColor: Color(0xFFF97316),
    ),
    PresetAvatarOption(
      key: 'preset:avocado',
      label: 'Alpukat',
      emoji: '🥑',
      bgColor: Color(0xFFDCFCE7),
      ringColor: Color(0xFF22C55E),
    ),
    PresetAvatarOption(
      key: 'preset:watermelon',
      label: 'Semangka',
      emoji: '🍉',
      bgColor: Color(0xFFFCE7F3),
      ringColor: Color(0xFFEC4899),
    ),
    PresetAvatarOption(
      key: 'preset:grape',
      label: 'Anggur',
      emoji: '🍇',
      bgColor: Color(0xFFF3E8FF),
      ringColor: Color(0xFF9333EA),
    ),
    PresetAvatarOption(
      key: 'preset:pineapple',
      label: 'Nanas',
      emoji: '🍍',
      bgColor: Color(0xFFFEF9C3),
      ringColor: Color(0xFFEAB308),
    ),
    PresetAvatarOption(
      key: 'preset:peach',
      label: 'Peach',
      emoji: '🍑',
      bgColor: Color(0xFFFFE4E1),
      ringColor: Color(0xFFFB7185),
    ),
    PresetAvatarOption(
      key: 'preset:bubbles',
      label: 'Fresh Bubble',
      emoji: '🫧',
      bgColor: Color(0xFFE0F2FE),
      ringColor: Color(0xFF0284C7),
    ),
  ];

  static PresetAvatarOption? findPreset(String? rawValue) {
    final val = (rawValue ?? '').trim();
    if (!val.startsWith('preset:')) return null;
    for (final opt in presetAvatars) {
      if (opt.key == val) return opt;
    }
    return null;
  }

  static Uint8List? decodeDataUrlBytes(String? rawValue) {
    final val = (rawValue ?? '').trim();
    if (!val.startsWith('data:image')) return null;
    final commaIdx = val.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= val.length) return null;
    try {
      return base64Decode(val.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  String id = '';
  String name = '';
  String phone = '';
  String email = '';
  String address = '';
  String role = 'customer';
  String avatarUrl = defaultAvatarUrl;

  bool _isSyncing = false;

  void update({
    String? id,
    required String name,
    required String phone,
    required String email,
    required String address,
    String? role,
    String? avatarUrl,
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
    if (avatarUrl != null && avatarUrl.trim().isNotEmpty) {
      this.avatarUrl = avatarUrl.trim();
    }
    notifyListeners();
  }

  void updateAvatar(String newAvatarUrl) {
    final cleaned = newAvatarUrl.trim();
    if (cleaned.isEmpty) return;
    avatarUrl = cleaned;
    notifyListeners();
  }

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
            .select('id, name, email, phone, address, role, avatar_url')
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
              .select('id, name, email, phone, address, role, avatar_url')
              .eq('email', targetEmail)
              .maybeSingle();
          if (byEmail != null) {
            row = Map<String, dynamic>.from(byEmail);
          }
        }
      }

      if (row != null) {
        final dbAddress = row['address'];
        final dbAvatar = (row['avatar_url'] ?? '').toString().trim();
        update(
          id: (row['id'] ?? '').toString(),
          name: (row['name'] ?? name).toString(),
          phone: (row['phone'] ?? phone).toString(),
          email: (row['email'] ?? email).toString(),
          address: dbAddress == null ? '' : dbAddress.toString().trim(),
          role: (row['role'] ?? role).toString(),
          avatarUrl: dbAvatar.isNotEmpty ? dbAvatar : avatarUrl,
        );
      }
    } catch (_) {
    } finally {
      _isSyncing = false;
    }
  }
}

/// Widget avatar serbaguna yang otomatis merender:
/// 1. Preset avatar emoji (misal: preset:strawberry)
/// 2. Foto upload Base64 (data:image/...)
/// 3. Foto URL jaringan (https://...)
/// 4. Fallback inisial nama jika kosong/gagal muat
class UserAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String fallbackName;
  final double size;
  final double borderWidth;
  final Color borderColor;
  final Color fallbackBgColor;
  final List<BoxShadow>? boxShadow;

  const UserAvatarWidget({
    super.key,
    required this.avatarUrl,
    required this.fallbackName,
    this.size = 44,
    this.borderWidth = 0,
    this.borderColor = Colors.white,
    this.fallbackBgColor = const Color(0xFF338CA8),
    this.boxShadow,
  });

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final raw = (avatarUrl ?? '').trim();
    final preset = UserProfileStore.findPreset(raw);
    final memoryBytes = UserProfileStore.decodeDataUrlBytes(raw);

    Widget content;

    if (preset != null) {
      content = Container(
        color: preset.bgColor,
        alignment: Alignment.center,
        child: Text(
          preset.emoji,
          style: TextStyle(fontSize: size * 0.52, height: 1.1),
        ),
      );
    } else if (memoryBytes != null) {
      content = Image.memory(
        memoryBytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _buildInitialsFallback(),
      );
    } else if (raw.startsWith('http://') || raw.startsWith('https://')) {
      content = Image.network(
        raw,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildInitialsFallback(),
      );
    } else {
      content = _buildInitialsFallback();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: borderWidth > 0
            ? Border.all(color: borderColor, width: borderWidth)
            : null,
        boxShadow: boxShadow,
      ),
      child: ClipOval(child: content),
    );
  }

  Widget _buildInitialsFallback() {
    return Container(
      color: fallbackBgColor,
      alignment: Alignment.center,
      child: Text(
        _initials(fallbackName),
        style: GoogleFonts.poppins(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}