import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ormawa_mobile/core/api_config.dart';
import 'package:ormawa_mobile/core/api_exception.dart';
import 'package:ormawa_mobile/main.dart';
import 'package:ormawa_mobile/models/anggota_model.dart';
import 'package:ormawa_mobile/models/kegiatan_model.dart';
import 'package:ormawa_mobile/models/master_models.dart';
import 'package:ormawa_mobile/models/ukm_model.dart';
import 'package:ormawa_mobile/models/user_account_model.dart';
import 'package:ormawa_mobile/models/user_session.dart';
import 'package:ormawa_mobile/screens/dialogs/user_account_dialogs.dart';
import 'package:ormawa_mobile/services/auth_service.dart';
import 'package:ormawa_mobile/widgets/jabatan_autocomplete_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Model parsing & role checks', () {
    test('parses stringified integer fields from PHP/PostgreSQL safely', () {
      final ukm = UkmModel.fromJson({
        'id_ukm': '5',
        'nama_ukm': 'UKM Robotika',
        'jenis': 'UKM',
        'status': 'aktif',
        'nama_kategori': 'Teknologi',
        'version': '3',
        'jumlah_anggota_aktif': '24',
        'jumlah_pengurus': '6',
      });
      expect(ukm.idUkm, 5);
      expect(ukm.version, 3);
      expect(ukm.jumlahAnggota, 24);
      expect(ukm.jumlahPengurus, 6);
      expect(ukm.namaKategori, 'Teknologi');

      final anggota = AnggotaModel.fromJson({
        'id_keanggotaan': '12',
        'id_ukm': '5',
        'nim': '2305181001',
        'nama': 'Andrew Simanjuntak',
        'id_divisi': '2',
        'nama_divisi': 'Riset',
        'id_jabatan': '1',
        'nama_jabatan': 'Anggota',
        'status': 'aktif',
        'version': '4',
      });
      expect(anggota.idKeanggotaan, 12);
      expect(anggota.idDivisi, 2);
      expect(anggota.version, 4);
      expect(anggota.isAktif, isTrue);
      expect(anggota.isKeluar, isFalse);

      final pendingAnggota = AnggotaModel.fromJson({
        'id_keanggotaan': '13',
        'id_ukm': '5',
        'nim': '2305181002',
        'nama': 'Calon Anggota',
        'status': 'pending',
        'version': '1',
      });
      expect(pendingAnggota.isPending, isTrue);
      expect(
        AnggotaModel.allowedStatus,
        ['pending', 'aktif', 'nonaktif', 'keluar', 'ditolak'],
      );

      final kegiatan = KegiatanModel.fromJson({
        'id_kegiatan': '9',
        'id_ukm': '5',
        'nama_kegiatan': 'Rapat Kerja',
        'tanggal_mulai': '2026-12-01 09:00:00',
        'tanggal_selesai': '2026-12-01 12:00:00',
        'version': '2',
      });
      expect(kegiatan.idKegiatan, 9);
      expect(kegiatan.version, 2);
      expect(kegiatan.mulaiDateTime, isNotNull);
    });

    test('UserProfile.canManageUkm enforces admin, pengurus, mahasiswa rules', () {
      const admin = UserProfile(idUser: 1, username: 'admin', role: 'admin');
      const pengurus = UserProfile(
        idUser: 2,
        username: 'pengurus1',
        role: 'pengurus',
        idUkm: 3,
      );
      const mahasiswa = UserProfile(
        idUser: 3,
        username: '2305181001',
        role: 'mahasiswa',
      );

      expect(admin.canManageUkm(3), isTrue);
      expect(admin.canManageUkm(99), isTrue);
      expect(pengurus.canManageUkm(3), isTrue);
      expect(pengurus.canManageUkm(4), isFalse);
      expect(mahasiswa.canManageUkm(3), isFalse);
    });

    test('supports all 5 jenis Ormawa and parses UserAccountModel safely', () {
      expect(
        UkmModel.allowedJenis,
        ['UKM', 'LPM', 'HMPS', 'Eksekutif', 'Legislatif'],
      );
      final account = UserAccountModel.fromJson({
        'id_user': '7',
        'username': 'pengurus_hmps',
        'role': 'pengurus',
        'id_ukm': '12',
        'nama_ukm': 'HMPS TRPL',
        'is_active': '1',
      });
      expect(account.idUser, 7);
      expect(account.idUkm, 12);
      expect(account.isActive, isTrue);

      const mhs = UserProfile(
        idUser: 9,
        username: 'mhs_user',
        role: 'mahasiswa',
        nim: '2305181001',
      );
      expect(mhs.effectiveNim, '2305181001');
    });

    test('ApiConfig normalizes trailing slash and builds swagger URL', () {
      expect(
        ApiConfig.normalizeBaseUrl('http://192.168.100.20:8080/api/v1/'),
        'http://192.168.100.20:8080/api/v1',
      );
      expect(
        ApiConfig.swaggerUrlFrom(ApiConfig.renderOnlineUrl),
        'https://mdcs-kelompok1-api-ormawa.onrender.com/docs/index.html',
      );
    });
  });

  testWidgets('Shows LoginScreen when unauthenticated and allows opening server settings',
      (WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    final authService = AuthService(storage: prefs);
    await authService.initialize();

    await tester.pumpWidget(OrmawaMobileApp(authService: authService));
    await tester.pumpAndSettle();

    expect(find.text('Ormawa TRPL Polmed'), findsOneWidget);
    expect(find.text('Masuk ke App Mobile'), findsOneWidget);
    expect(find.text('Daftar Akun Mahasiswa (NIM)'), findsOneWidget);
    expect(find.text('Lupa Password?'), findsOneWidget);
    expect(find.text('Ubah'), findsOneWidget);

    await tester.ensureVisible(find.text('Lupa Password?'));
    await tester.tap(find.text('Lupa Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password Mahasiswa'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password Mahasiswa'), findsNothing);

    await tester.ensureVisible(find.text('Ubah'));
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();

    expect(find.text('Konfigurasi Server Web API'), findsOneWidget);
    expect(find.text('Render Online (Default)'), findsOneWidget);
    expect(find.text('Emulator Android (Lokal)'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Konfigurasi Server Web API'), findsNothing);
  });

  testWidgets('JabatanAutocompleteField filters and selects jabatan via text',
      (WidgetTester tester) async {
    const items = [
      JabatanModel(idJabatan: 5, namaJabatan: 'Anggota', isPengurus: false),
      JabatanModel(
        idJabatan: 10,
        namaJabatan: 'Wakil Komisi 1',
        isPengurus: true,
      ),
      JabatanModel(idJabatan: 1, namaJabatan: 'Ketua', isPengurus: true),
    ];
    int? selectedId = 5;
    JabatanSelection? lastSelection;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Padding(
              padding: const EdgeInsets.all(16),
              child: JabatanAutocompleteField(
                jabatanList: items,
                selectedJabatanId: selectedId,
                onSelectionChanged: (sel) => setState(() {
                  selectedId = sel.idJabatan;
                  lastSelection = sel;
                }),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'komisi');
    await tester.pumpAndSettle();
    expect(find.text('Wakil Komisi 1'), findsOneWidget);

    await tester.tap(find.text('Wakil Komisi 1'));
    await tester.pumpAndSettle();
    expect(selectedId, 10);

    // Ketik jabatan dinamis baru yang belum ada di master
    await tester.enterText(find.byType(TextField), 'Wakil Ketua Komisi 1');
    await tester.pumpAndSettle();
    expect(selectedId, isNull);
    expect(lastSelection?.namaJabatanBaru, 'Wakil Ketua Komisi 1');
    expect(lastSelection?.isPengurus, isTrue);
    expect(find.textContaining('otomatis dibuat di server'), findsOneWidget);
  });

  test('ApiException distinguishes active Ormawa 409 from version 409', () {
    const activeConflict = ApiException(
      message: 'Mahasiswa sudah terdaftar aktif di DPM.',
      statusCode: 409,
      activeUkmId: 15,
      activeUkmName: 'DPM',
    );
    expect(activeConflict.isConflict, isTrue);
    expect(activeConflict.isActiveOrmawaConflict, isTrue);
    expect(activeConflict.isVersionConflict, isFalse);

    const versionConflict = ApiException(
      message: 'Konflik versi data',
      statusCode: 409,
      currentVersion: 4,
    );
    expect(versionConflict.isConflict, isTrue);
    expect(versionConflict.isActiveOrmawaConflict, isFalse);
    expect(versionConflict.isVersionConflict, isTrue);
  });

  testWidgets('showUserDetailDialog shows student details and Bcrypt notice',
      (WidgetTester tester) async {
    const account = UserAccountModel(
      idUser: 6,
      username: '2405181082',
      role: 'mahasiswa',
      isActive: true,
      nim: '2405181082',
      namaMahasiswa: 'ANDREW CHOKY TUANI SIMANJUNTAK',
      kelas: 'TRPL 5B',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showUserDetailDialog(context, user: account),
              child: const Text('Buka Detail'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Detail'));
    await tester.pumpAndSettle();

    expect(find.text('ANDREW CHOKY TUANI SIMANJUNTAK'), findsNWidgets(2));
    expect(find.text('2405181082'), findsNWidgets(2));
    expect(find.text('TRPL 5B'), findsOneWidget);
    expect(find.textContaining('Terenkripsi Bcrypt'), findsOneWidget);
  });
}
