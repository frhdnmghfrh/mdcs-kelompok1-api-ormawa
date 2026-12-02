import '../core/json_helpers.dart';

class UserAccountModel {
  const UserAccountModel({
    required this.idUser,
    required this.username,
    required this.role,
    required this.isActive,
    this.idMahasiswa,
    this.idUkm,
    this.namaUkm,
    this.nim,
    this.namaMahasiswa,
    this.kelas,
    this.lastLoginAt,
    this.createdAt,
  });

  final int idUser;
  final String username;
  final String role;
  final bool isActive;
  final int? idMahasiswa;
  final int? idUkm;
  final String? namaUkm;
  final String? nim;
  final String? namaMahasiswa;
  final String? kelas;
  final String? lastLoginAt;
  final String? createdAt;

  factory UserAccountModel.fromJson(Map<String, dynamic> json) {
    return UserAccountModel(
      idUser: parseInt(json['id_user']),
      username: parseString(json['username']),
      role: parseString(json['role']),
      isActive: parseBool(json['is_active'], fallback: true),
      idMahasiswa: parseNullableInt(json['id_mahasiswa']),
      idUkm: parseNullableInt(json['id_ukm']),
      namaUkm: parseNullableString(json['nama_ukm']),
      nim: parseNullableString(json['nim']),
      namaMahasiswa: parseNullableString(json['nama_mahasiswa']),
      kelas: parseNullableString(json['kelas']),
      lastLoginAt: parseNullableString(json['last_login_at']),
      createdAt: parseNullableString(json['created_at']),
    );
  }
}
