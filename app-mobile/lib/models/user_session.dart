import '../core/json_helpers.dart';

class UserProfile {
  const UserProfile({
    required this.idUser,
    required this.username,
    required this.role,
    this.idUkm,
  });

  final int idUser;
  final String username;
  final String role;
  final int? idUkm;

  bool get isAdmin => role == 'admin';
  bool get isPengurus => role == 'pengurus';
  bool get isMahasiswa => role == 'mahasiswa';

  bool canManageUkm(int targetUkmId) {
    if (isAdmin) return true;
    if (isPengurus && idUkm != null && idUkm == targetUkmId) return true;
    return false;
  }

  String get roleLabel {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'pengurus':
        return 'Pengurus UKM';
      case 'mahasiswa':
        return 'Mahasiswa';
      default:
        return role;
    }
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      idUser: parseInt(json['id_user']),
      username: parseString(json['username']),
      role: parseString(json['role']),
      idUkm: parseNullableInt(json['id_ukm']),
    );
  }
}
