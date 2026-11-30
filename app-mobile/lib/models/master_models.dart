import '../core/json_helpers.dart';

class KategoriModel {
  const KategoriModel({
    required this.idKategori,
    required this.namaKategori,
  });

  final int idKategori;
  final String namaKategori;

  factory KategoriModel.fromJson(Map<String, dynamic> json) {
    return KategoriModel(
      idKategori: parseInt(json['id_kategori']),
      namaKategori: parseString(json['nama_kategori']),
    );
  }
}

class JabatanModel {
  const JabatanModel({
    required this.idJabatan,
    required this.namaJabatan,
    this.isPengurus = false,
  });

  final int idJabatan;
  final String namaJabatan;
  final bool isPengurus;

  factory JabatanModel.fromJson(Map<String, dynamic> json) {
    return JabatanModel(
      idJabatan: parseInt(json['id_jabatan']),
      namaJabatan: parseString(json['nama_jabatan']),
      isPengurus: parseBool(json['is_pengurus']),
    );
  }
}
