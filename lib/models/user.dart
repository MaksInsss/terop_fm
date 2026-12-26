import '../core/json_helpers.dart';

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.about,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
    id: asInt(j['id']),
    name: asString(j['name']),
    email: asString(j['email']),
    role: asString(j['role'], 'user'),
    avatarUrl: _blankToNull(asNullableString(j['avatar_url'])),
    about: _blankToNull(asNullableString(j['about'])),
  );

  static String? _blankToNull(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v;

  final int id;
  final String name;
  final String email;

  /// 'admin' atau 'user' (pekerja).
  final String role;

  /// URL foto profil; null bila belum pernah diunggah.
  final String? avatarUrl;

  /// Cerita singkat tentang pengguna; opsional.
  final String? about;

  bool get isAdmin => role == 'admin';
  bool get hasAvatar => avatarUrl != null;
}