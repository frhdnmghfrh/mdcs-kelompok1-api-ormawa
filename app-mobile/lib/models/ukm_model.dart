import '../core/json_helpers.dart';

class UkmModel {
  static const List<String> allowedJenis = [
    'UKM',
    'LPM',
    'HMPS',
    'Eksekutif',
    'Legislatif',
  ];

  const UkmModel({
    required this.idUkm,
    required this.namaUkm,
    required this.jenis,
    required this.status,
    this.idKategori,
    this.namaKategori,
    this.deskripsi,
    this.version = 1,
    this.jumlahAnggota,
    this.jumlahPengurus,
    this.jumlahDivisi,
    this.jumlahKegiatan,
  });

  final int idUkm;
  final String namaUkm;
  final String jenis;
  final String status;
  final int? idKategori;
  final String? namaKategori;
  final String? deskripsi;
  final int version;
  final int? jumlahAnggota;
  final int? jumlahPengurus;
  final int? jumlahDivisi;
  final int? jumlahKegiatan;

  factory UkmModel.fromJson(Map<String, dynamic> json) {
    return UkmModel(
      idUkm: parseInt(json['id_ukm']),
      namaUkm: parseString(json['nama_ukm']),
      jenis: parseString(json['jenis'], fallback: 'UKM'),
      status: parseString(json['status'], fallback: 'aktif'),
      idKategori: parseNullableInt(json['id_kategori']),
      namaKategori: parseNullableString(
        json['nama_kategori'] ?? json['kategori'],
      ),
      deskripsi: parseNullableString(json['deskripsi']),
      version: parseInt(json['version'], fallback: 1),
      jumlahAnggota: parseNullableInt(
        json['jumlah_anggota_aktif'] ??
            json['jumlah_anggota'] ??
            json['total_anggota'] ??
            json['anggota_aktif'] ??
            json['jml_anggota'],
      ),
      jumlahPengurus: parseNullableInt(
        json['jumlah_pengurus'] ?? json['total_pengurus'],
      ),
      jumlahDivisi: parseNullableInt(
        json['jumlah_divisi'] ?? json['total_divisi'] ?? json['jml_divisi'],
      ),
      jumlahKegiatan: parseNullableInt(
        json['jumlah_kegiatan'] ??
            json['total_kegiatan'] ??
            json['jml_kegiatan'],
      ),
    );
  }
}
