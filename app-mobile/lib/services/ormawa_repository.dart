import '../core/api_client.dart';
import '../core/json_helpers.dart';
import '../models/anggota_model.dart';
import '../models/divisi_model.dart';
import '../models/kegiatan_model.dart';
import '../models/master_models.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';

class OrmawaRepository {
  OrmawaRepository(this._client);

  final ApiClient _client;

  // Data pendukung
  Future<List<KategoriModel>> getKategori() async {
    final res = await _client.get('/kategori');
    return asJsonList(res.data).map(KategoriModel.fromJson).toList();
  }

  Future<List<JabatanModel>> getJabatan() async {
    final res = await _client.get('/jabatan');
    return asJsonList(res.data).map(JabatanModel.fromJson).toList();
  }

  // UKM
  Future<PaginatedResult<UkmModel>> getUkmList({
    int page = 1,
    int perPage = 10,
    String? query,
    String? jenis,
    String? status,
  }) async {
    final res = await _client.get(
      '/ukm',
      queryParameters: {
        'page': page,
        'per_page': perPage,
        'q': query,
        'jenis': jenis,
        'status': status,
      },
    );
    return PaginatedResult(
      items: asJsonList(res.data).map(UkmModel.fromJson).toList(),
      meta: PaginationMeta.fromJson(res.meta),
    );
  }

  Future<UkmModel> getUkmDetail(int idUkm) async {
    final res = await _client.get('/ukm/$idUkm');
    return UkmModel.fromJson(asJsonMap(res.data));
  }

  Future<UkmModel> createUkm({
    required int idKategori,
    required String jenis,
    required String namaUkm,
    String? deskripsi,
    String status = 'aktif',
  }) async {
    final res = await _client.post(
      '/ukm',
      data: {
        'id_kategori': idKategori,
        'jenis': jenis,
        'nama_ukm': namaUkm.trim(),
        'deskripsi': deskripsi?.trim().isEmpty ?? true ? null : deskripsi!.trim(),
        'status': status,
      },
    );
    return UkmModel.fromJson(asJsonMap(res.data));
  }

  Future<UkmModel> updateUkmAdmin({
    required int idUkm,
    required int idKategori,
    required String jenis,
    required String namaUkm,
    required String status,
    required int version,
    String? deskripsi,
  }) async {
    final res = await _client.put(
      '/ukm/$idUkm',
      data: {
        'id_kategori': idKategori,
        'jenis': jenis,
        'nama_ukm': namaUkm.trim(),
        'deskripsi': deskripsi?.trim() ?? '',
        'status': status,
        'version': version,
      },
    );
    return UkmModel.fromJson(asJsonMap(res.data));
  }

  Future<UkmModel> updateUkmPengurus({
    required int idUkm,
    required String deskripsi,
    required int version,
  }) async {
    final res = await _client.put(
      '/ukm/$idUkm',
      data: {
        'deskripsi': deskripsi.trim(),
        'version': version,
      },
    );
    return UkmModel.fromJson(asJsonMap(res.data));
  }

  Future<String> deleteUkm(int idUkm) async {
    final res = await _client.delete('/ukm/$idUkm');
    return res.message;
  }

  // Divisi
  Future<List<DivisiModel>> getDivisiList(int idUkm) async {
    final res = await _client.get('/ukm/$idUkm/divisi');
    return asJsonList(res.data).map(DivisiModel.fromJson).toList();
  }

  Future<DivisiModel> createDivisi({
    required int idUkm,
    required String namaDivisi,
  }) async {
    final res = await _client.post(
      '/ukm/$idUkm/divisi',
      data: {'nama_divisi': namaDivisi.trim()},
    );
    return DivisiModel.fromJson(asJsonMap(res.data));
  }

  Future<String> deleteDivisi(int idDivisi) async {
    final res = await _client.delete('/divisi/$idDivisi');
    return res.message;
  }

  // Kegiatan
  Future<PaginatedResult<KegiatanModel>> getKegiatanList({
    required int idUkm,
    int page = 1,
    int perPage = 10,
    String? query,
  }) async {
    final res = await _client.get(
      '/ukm/$idUkm/kegiatan',
      queryParameters: {
        'page': page,
        'per_page': perPage,
        'q': query,
      },
    );
    return PaginatedResult(
      items: asJsonList(res.data).map(KegiatanModel.fromJson).toList(),
      meta: PaginationMeta.fromJson(res.meta),
    );
  }

  Future<KegiatanModel> createKegiatan({
    required int idUkm,
    required String namaKegiatan,
    required String tanggalMulai,
    required String tanggalSelesai,
    String? deskripsi,
    String? lokasi,
  }) async {
    final res = await _client.post(
      '/ukm/$idUkm/kegiatan',
      data: {
        'nama_kegiatan': namaKegiatan.trim(),
        'deskripsi': deskripsi?.trim().isEmpty ?? true ? null : deskripsi!.trim(),
        'lokasi': lokasi?.trim().isEmpty ?? true ? null : lokasi!.trim(),
        'tanggal_mulai': tanggalMulai,
        'tanggal_selesai': tanggalSelesai,
      },
    );
    return KegiatanModel.fromJson(asJsonMap(res.data));
  }

  Future<KegiatanModel> updateKegiatan({
    required int idKegiatan,
    required String namaKegiatan,
    required String tanggalMulai,
    required String tanggalSelesai,
    required int version,
    String? deskripsi,
    String? lokasi,
  }) async {
    final res = await _client.put(
      '/kegiatan/$idKegiatan',
      data: {
        'nama_kegiatan': namaKegiatan.trim(),
        'deskripsi': deskripsi?.trim().isEmpty ?? true ? null : deskripsi!.trim(),
        'lokasi': lokasi?.trim().isEmpty ?? true ? null : lokasi!.trim(),
        'tanggal_mulai': tanggalMulai,
        'tanggal_selesai': tanggalSelesai,
        'version': version,
      },
    );
    return KegiatanModel.fromJson(asJsonMap(res.data));
  }

  Future<String> deleteKegiatan(int idKegiatan) async {
    final res = await _client.delete('/kegiatan/$idKegiatan');
    return res.message;
  }

  // Anggota
  Future<PaginatedResult<AnggotaModel>> getAnggotaList({
    required int idUkm,
    int page = 1,
    int perPage = 10,
    String? status,
    int? idDivisi,
    String? query,
  }) async {
    final res = await _client.get(
      '/ukm/$idUkm/anggota',
      queryParameters: {
        'page': page,
        'per_page': perPage,
        'status': status,
        'divisi': idDivisi,
        'q': query,
      },
    );
    return PaginatedResult(
      items: asJsonList(res.data).map(AnggotaModel.fromJson).toList(),
      meta: PaginationMeta.fromJson(res.meta),
    );
  }

  Future<AnggotaModel> updateAnggota({
    required int idKeanggotaan,
    required int idJabatan,
    required String status,
    required int version,
    int? idDivisi,
  }) async {
    final payload = <String, dynamic>{
      'id_jabatan': idJabatan,
      'status': status,
      'version': version,
    };
    if (idDivisi != null) {
      payload['id_divisi'] = idDivisi;
    }
    final res = await _client.put('/anggota/$idKeanggotaan', data: payload);
    return AnggotaModel.fromJson(asJsonMap(res.data));
  }

  Future<String> leaveUkm({
    required int idKeanggotaan,
    required int version,
  }) async {
    final res = await _client.delete(
      '/anggota/$idKeanggotaan',
      queryParameters: {'version': version},
    );
    return res.message;
  }
}
