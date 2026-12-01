import 'package:flutter_test/flutter_test.dart';
import 'package:ormawa_mobile/core/api_config.dart';
import 'package:ormawa_mobile/main.dart';
import 'package:ormawa_mobile/models/anggota_model.dart';
import 'package:ormawa_mobile/models/kegiatan_model.dart';
import 'package:ormawa_mobile/models/ukm_model.dart';
import 'package:ormawa_mobile/models/user_session.dart';
import 'package:ormawa_mobile/services/auth_service.dart';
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
      expect(anggota.isKeluar, isFalse);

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
    expect(find.text('Ubah'), findsOneWidget);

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
}
