import '../core/api_client.dart';
import '../core/json_helpers.dart';
import '../models/anggota_model.dart';
import '../models/divisi_model.dart';
import '../models/kegiatan_model.dart';
import '../models/master_models.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';
import '../models/user_account_model.dart';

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

  Future<JabatanModel> createJabatan({
    required String namaJabatan,
    bool isPengurus = false,
  }) async {
    final res = await _client.post(
      '/jabatan',
      data: {
        'nama_jabatan': namaJabatan.trim(),
        'is_pengurus': isPengurus ? 1 : 0,
      },
    );
    return JabatanModel.fromJson(asJsonMap(res.data));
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

  Future<AnggotaModel> createAnggota({
    required int idUkm,
    required String nim,
    int? idDivisi,
    int? idJabatan,
    String? namaJabatan,
    bool? isPengurus,
    String? nama,
    String? kelas,
  }) async {
    final payload = <String, dynamic>{
      'nim': nim.trim(),
    };
    if (idDivisi != null) {
      payload['id_divisi'] = idDivisi;
    }
    if (idJabatan != null) {
      payload['id_jabatan'] = idJabatan;
    } else if (namaJabatan != null && namaJabatan.trim().isNotEmpty) {
      payload['nama_jabatan'] = namaJabatan.trim();
      if (isPengurus != null) {
        payload['is_pengurus'] = isPengurus ? 1 : 0;
      }
    }
    if (nama != null && nama.trim().isNotEmpty) {
      payload['nama'] = nama.trim();
    }
    if (kelas != null && kelas.trim().isNotEmpty) {
      payload['kelas'] = kelas.trim();
    }
    final res = await _client.post('/ukm/$idUkm/anggota', data: payload);
    return AnggotaModel.fromJson(asJsonMap(res.data));
  }

  Future<AnggotaModel> updateAnggota({
    required int idKeanggotaan,
    int? idJabatan,
    String? namaJabatan,
    bool? isPengurus,
    required String status,
    required int version,
    int? idDivisi,
  }) async {
    final payload = <String, dynamic>{
      'status': status,
      'version': version,
    };
    if (idJabatan != null) {
      payload['id_jabatan'] = idJabatan;
    } else if (namaJabatan != null && namaJabatan.trim().isNotEmpty) {
      payload['nama_jabatan'] = namaJabatan.trim();
      if (isPengurus != null) {
        payload['is_pengurus'] = isPengurus ? 1 : 0;
      }
    }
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

  // Manajemen Pengguna (khusus admin)
  Future<PaginatedResult<UserAccountModel>> getUsersList({
    int page = 1,
    int perPage = 10,
    String? role,
    int? idUkm,
    String? search,
  }) async {
    final res = await _client.get(
      '/users',
      queryParameters: {
        'page': page,
        'per_page': perPage,
        'role': role,
        'id_ukm': idUkm,
        'search': search,
      },
    );
    return PaginatedResult(
      items: asJsonList(res.data).map(UserAccountModel.fromJson).toList(),
      meta: PaginationMeta.fromJson(res.meta),
    );
  }

  Future<UserAccountModel> createUser({
    required String username,
    required String password,
    required String role,
    int? idUkm,
    String? nim,
    String? nama,
    String? kelas,
    int isActive = 1,
  }) async {
    final payload = <String, dynamic>{
      'username': username.trim(),
      'password': password,
      'role': role,
      'is_active': isActive,
    };
    if (idUkm != null) {
      payload['id_ukm'] = idUkm;
    }
    if (nim != null && nim.trim().isNotEmpty) {
      payload['nim'] = nim.trim();
    }
    if (nama != null && nama.trim().isNotEmpty) {
      payload['nama'] = nama.trim();
    }
    if (kelas != null && kelas.trim().isNotEmpty) {
      payload['kelas'] = kelas.trim();
    }
    final res = await _client.post('/users', data: payload);
    return UserAccountModel.fromJson(asJsonMap(res.data));
  }

  Future<UserAccountModel> updateUser({
    required int idUser,
    String? username,
    String? password,
    int? isActive,
    String? role,
    int? idUkm,
  }) async {
    final payload = <String, dynamic>{};
    if (username != null && username.trim().isNotEmpty) {
      payload['username'] = username.trim();
    }
    if (password != null && password.isNotEmpty) {
      payload['password'] = password;
    }
    if (isActive != null) {
      payload['is_active'] = isActive;
    }
    if (role != null && role.trim().isNotEmpty) {
      payload['role'] = role.trim();
    }
    if (idUkm != null) {
      payload['id_ukm'] = idUkm;
    }
    final res = await _client.put('/users/$idUser', data: payload);
    return UserAccountModel.fromJson(asJsonMap(res.data));
  }
}
