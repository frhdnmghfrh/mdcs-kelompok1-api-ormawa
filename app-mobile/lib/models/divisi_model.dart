import '../core/json_helpers.dart';

class DivisiModel {
  const DivisiModel({
    required this.idDivisi,
    required this.idUkm,
    required this.namaDivisi,
  });

  final int idDivisi;
  final int idUkm;
  final String namaDivisi;

  factory DivisiModel.fromJson(Map<String, dynamic> json) {
    return DivisiModel(
      idDivisi: parseInt(json['id_divisi']),
      idUkm: parseInt(json['id_ukm']),
      namaDivisi: parseString(json['nama_divisi']),
    );
  }
}
