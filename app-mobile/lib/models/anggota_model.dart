import '../core/json_helpers.dart';

class AnggotaModel {
  const AnggotaModel({
    required this.idKeanggotaan,
    required this.idUkm,
    required this.nim,
    required this.nama,
    required this.status,
    required this.version,
    this.idMahasiswa,
    this.idDivisi,
    this.namaDivisi,
    this.idJabatan,
    this.namaJabatan,
    this.isPengurus = false,
    this.tanggalGabung,
    this.tanggalKeluar,
    this.prodi,
    this.sumberData,
  });

  final int idKeanggotaan;
  final int idUkm;
  final int? idMahasiswa;
  final String nim;
  final String nama;
  final String status;
  final int version;
  final int? idDivisi;
  final String? namaDivisi;
  final int? idJabatan;
  final String? namaJabatan;
  final bool isPengurus;
  final String? tanggalGabung;
  final String? tanggalKeluar;
  final String? prodi;
  final String? sumberData;

  static const List<String> allowedStatus = [
    'pending',
    'aktif',
    'nonaktif',
    'keluar',
    'ditolak',
  ];

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isAktif => status.toLowerCase() == 'aktif';
  bool get isKeluar => status.toLowerCase() == 'keluar';
  bool get isDitolak => status.toLowerCase() == 'ditolak';

  factory AnggotaModel.fromJson(Map<String, dynamic> json) {
    return AnggotaModel(
      idKeanggotaan: parseInt(json['id_keanggotaan']),
      idUkm: parseInt(json['id_ukm']),
      idMahasiswa: parseNullableInt(json['id_mahasiswa']),
      nim: parseString(json['nim']),
      nama: parseString(json['nama']),
      status: parseString(json['status'], fallback: 'aktif'),
      version: parseInt(json['version'], fallback: 1),
      idDivisi: parseNullableInt(json['id_divisi']),
      namaDivisi: parseNullableString(json['nama_divisi'] ?? json['divisi']),
      idJabatan: parseNullableInt(json['id_jabatan']),
      namaJabatan: parseNullableString(json['nama_jabatan'] ?? json['jabatan']),
      isPengurus: parseBool(json['is_pengurus']),
      tanggalGabung: parseNullableString(
        json['tanggal_bergabung'] ?? json['tanggal_gabung'],
      ),
      tanggalKeluar: parseNullableString(json['tanggal_keluar']),
      prodi: parseNullableString(
        json['kelas'] ?? json['prodi'] ?? json['program_studi'],
      ),
      sumberData: parseNullableString(json['sumber_data']),
    );
  }
}
