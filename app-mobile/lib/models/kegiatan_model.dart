import '../core/json_helpers.dart';

class KegiatanModel {
  const KegiatanModel({
    required this.idKegiatan,
    required this.idUkm,
    required this.namaKegiatan,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    this.deskripsi,
    this.lokasi,
    this.version = 1,
  });

  final int idKegiatan;
  final int idUkm;
  final String namaKegiatan;
  final String? deskripsi;
  final String? lokasi;
  final String tanggalMulai;
  final String tanggalSelesai;
  final int version;

  DateTime? get mulaiDateTime => DateTime.tryParse(tanggalMulai.replaceFirst(' ', 'T'));
  DateTime? get selesaiDateTime =>
      DateTime.tryParse(tanggalSelesai.replaceFirst(' ', 'T'));

  factory KegiatanModel.fromJson(Map<String, dynamic> json) {
    return KegiatanModel(
      idKegiatan: parseInt(json['id_kegiatan']),
      idUkm: parseInt(json['id_ukm']),
      namaKegiatan: parseString(json['nama_kegiatan']),
      deskripsi: parseNullableString(json['deskripsi']),
      lokasi: parseNullableString(json['lokasi']),
      tanggalMulai: parseString(json['tanggal_mulai']),
      tanggalSelesai: parseString(json['tanggal_selesai']),
      version: parseInt(json['version'], fallback: 1),
    );
  }
}
