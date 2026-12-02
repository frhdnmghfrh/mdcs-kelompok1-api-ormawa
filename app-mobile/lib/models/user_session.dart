import '../core/json_helpers.dart';

class UserProfile {
  const UserProfile({
    required this.idUser,
    required this.username,
    required this.role,
    this.idUkm,
    this.idMahasiswa,
    this.nim,
    this.nama,
    this.kelas,
  });

  final int idUser;
  final String username;
  final String role;
  final int? idUkm;
  final int? idMahasiswa;
  final String? nim;
  final String? nama;
  final String? kelas;

  bool get isAdmin => role == 'admin';
  bool get isPengurus => role == 'pengurus';
  bool get isMahasiswa => role == 'mahasiswa';

  /// Display name: full student name if available, otherwise username.
  String get displayName =>
      (nama != null && nama!.trim().isNotEmpty) ? nama!.trim() : username;

  /// Effective NIM for mahasiswa accounts (from JWT nim claim or numeric username).
  String? get effectiveNim {
    if (nim != null && nim!.trim().isNotEmpty) return nim!.trim();
    if (RegExp(r'^[0-9]{6,20}$').hasMatch(username.trim())) {
      return username.trim();
    }
    return null;
  }

  /// 2-letter avatar initials derived from displayName.
  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    final clean = displayName.trim();
    if (clean.length >= 2) {
      return clean.substring(0, 2).toUpperCase();
    }
    return clean.isEmpty ? 'U' : clean.toUpperCase();
  }

  bool canManageUkm(int targetUkmId) {
    if (isAdmin) return true;
    if (isPengurus && idUkm != null && idUkm == targetUkmId) return true;
    return false;
  }

  String get roleLabel {
    switch (role) {
      case 'admin':
        return 'Administrator';
      case 'pengurus':
        return 'Pengurus Ormawa';
      case 'mahasiswa':
        return 'Mahasiswa';
      default:
        return role;
    }
  }

  UserProfile copyWith({
    String? nama,
    String? kelas,
    String? nim,
  }) {
    return UserProfile(
      idUser: idUser,
      username: username,
      role: role,
      idUkm: idUkm,
      idMahasiswa: idMahasiswa,
      nim: nim ?? this.nim,
      nama: nama ?? this.nama,
      kelas: kelas ?? this.kelas,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      idUser: parseInt(json['id_user']),
      username: parseString(json['username']),
      role: parseString(json['role']),
      idUkm: parseNullableInt(json['id_ukm']),
      idMahasiswa: parseNullableInt(json['id_mahasiswa']),
      nim: parseNullableString(json['nim']),
      nama: parseNullableString(json['nama'] ?? json['nama_mahasiswa']),
      kelas: parseNullableString(json['kelas']),
    );
  }
}
