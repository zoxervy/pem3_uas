import 'dart:convert';

import 'package:aplikasi_coffeeshop_ahmadyusuf/config/demo_login_config.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/auth_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/pesanan_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/pesanan.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/auth/login_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/widgets/kartu_bonus.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/widgets/qr_bayar_dialog.dart';
import 'package:provider/provider.dart';

import 'package:aplikasi_coffeeshop_ahmadyusuf/main.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  testWidgets('pembatalan oleh kasir menghentikan polling dialog QR', (tester) async {
    var calls = 0;
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        calls++;
        return _json({'id': 7, 'status': 'batal'});
      }),
    );
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => PesananController(api),
      child: MaterialApp(home: Builder(builder: (context) => TextButton(
        onPressed: () => tampilkanQrBayar(context, const Pesanan(id: 7, status: 'menunggu_pembayaran')),
        child: const Text('Buka'),
      ))),
    ));
    await tester.tap(find.text('Buka'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pesanan dibatalkan'), findsOneWidget);
    expect(find.text('Menunggu pembayaran...'), findsNothing);
    expect(find.text('Verifikasi & cetak struk'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    expect(calls, 1);
  });

  testWidgets('dialog QR waitress menawarkan cetak setelah server mengonfirmasi pembayaran', (tester) async {
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async => _json({'id': 7, 'status': 'lunas', 'metode_bayar': 'qris'})),
    );
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => PesananController(api),
      child: MaterialApp(home: Builder(builder: (context) => TextButton(
        onPressed: () => tampilkanQrBayar(context, const Pesanan(id: 7, status: 'menunggu_pembayaran')),
        child: const Text('Buka'),
      ))),
    ));
    await tester.tap(find.text('Buka'));
    await tester.pump();
    expect(find.text('Verifikasi & cetak struk'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi & cetak struk'), findsOneWidget);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tanpa sesi -> tampil halaman login; login salah menampilkan pesan', (tester) async {
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async => _json({'message': 'Username atau password salah.'}, 401)),
    );
    await tester.pumpWidget(AplikasiCoffeeShop(api: api));
    await tester.pumpAndSettle();

    expect(find.text('Aplikasi Coffee Shop'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);

    // kosong -> validasi lokal
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Username dan password wajib diisi.'), findsOneWidget);

    // salah -> pesan dari server
    await tester.enterText(find.byType(TextField).first, 'admin');
    await tester.enterText(find.byType(TextField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Username atau password salah.'), findsOneWidget);
  });

  testWidgets('pilih akun demo kasir -> masuk dashboard kasir', (tester) async {
    var loginCalls = 0;
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/login')) {
          loginCalls++;
          expect(jsonDecode(req.body), {'username': 'sari', 'password': 'kasir123'});
          return _json({
            'token': 't',
            'user': {'id': 4, 'nama': 'Sari', 'username': 'sari', 'role': 'kasir', 'aktif': true},
          });
        }
        if (p.endsWith('/dashboard')) {
          return _json({'role': 'kasir', 'pesanan_masuk': 2, 'menunggu_bayar': 1, 'pendapatan_hari_ini': 120000, 'tunai_shift': 0, 'transaksi_hari_ini': 3});
        }
        return _json({'message': 'x'}, 404);
      }),
    );
    await tester.pumpWidget(AplikasiCoffeeShop(api: api));
    await tester.pumpAndSettle();

    expect(find.text('Login Cepat'), findsOneWidget);
    expect(find.text('Username saja'), findsOneWidget);
    expect(
      find.text('Ketuk akun untuk mengisi username, lalu masukkan password secara manual.'),
      findsOneWidget,
    );

    final username = find.byType(TextField).first;
    final password = find.byType(TextField).last;

    await tester.tap(find.byKey(const Key('quick-login-admin')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(username).controller!.text, 'admin');
    expect(tester.widget<TextField>(password).controller!.text, isEmpty);
    expect(tester.widget<TextField>(password).focusNode!.hasFocus, isTrue);

    await tester.enterText(password, 'password akun sebelumnya');
    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);

    // Ganti ke akun lain: username berubah, password lama dihapus & disembunyikan lagi, tidak login otomatis
    await tester.tap(find.byKey(const Key('quick-login-sari')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(username).controller!.text, 'sari');
    expect(tester.widget<TextField>(password).controller!.text, isEmpty);
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    expect(tester.widget<TextField>(password).focusNode!.hasFocus, isTrue);
    expect(loginCalls, 0);

    await tester.enterText(password, 'kasir123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(loginCalls, 1);
    expect(find.text('Dashboard Kasir'), findsOneWidget);
    expect(find.text('Rp 120.000'), findsOneWidget);
    expect(find.textContaining('Tugaskan 2 pesanan baru'), findsOneWidget);
  });

  testWidgets('layout LoginView responsif untuk mobile sempit dan desktop tanpa overflow', (tester) async {
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async => _json({'message': 'x'}, 404)),
    );

    // 1. Mobile sangat sempit (320x640)
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final auth = AuthController(api);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthController>.value(
        value: auth,
        child: const MaterialApp(home: LoginView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Login Cepat')).dy,
      greaterThan(tester.getBottomLeft(find.text('Masuk')).dy),
    );
    for (final u in const ['admin', 'sari', 'rina', 'budi']) {
      expect(tester.getSize(find.byKey(Key('quick-login-$u'))).height, greaterThanOrEqualTo(48));
    }

    // 2. Mobile standar (360x640) - tetap rapi dalam 2 kolom tanpa overflow
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.byKey(const Key('quick-login-admin'))).dy,
      equals(tester.getTopLeft(find.byKey(const Key('quick-login-sari'))).dy),
    );

    // 3. Desktop (1280x800) - panel Login Cepat berada di samping form
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Login Cepat')).dx,
      greaterThan(tester.getTopRight(find.byType(TextField).first).dx),
    );
    for (final u in const ['admin', 'sari', 'rina', 'budi']) {
      expect(tester.getSize(find.byKey(Key('quick-login-$u'))).height, greaterThanOrEqualTo(48));
    }
  });

  test('DemoLoginConfig membatasi autofill password ke opt-in dan host loopback pada web', () {
    expect(DemoLoginConfig.isLoopbackHost('localhost'), isTrue);
    expect(DemoLoginConfig.isLoopbackHost('LOCALHOST'), isTrue);
    expect(DemoLoginConfig.isLoopbackHost('127.0.0.1'), isTrue);
    expect(DemoLoginConfig.isLoopbackHost('::1'), isTrue);
    expect(DemoLoginConfig.isLoopbackHost('[::1]'), isTrue);
    expect(DemoLoginConfig.isLoopbackHost('kopi.localhost'), isTrue);

    expect(DemoLoginConfig.isLoopbackHost(''), isFalse);
    expect(DemoLoginConfig.isLoopbackHost('example.com'), isFalse);
    expect(DemoLoginConfig.isLoopbackHost('192.168.1.10'), isFalse);
    expect(DemoLoginConfig.isLoopbackHost('evil-localhost.com'), isFalse);
    expect(DemoLoginConfig.isLoopbackHost('localhost.example.com'), isFalse);

    // Opt-in nonaktif -> selalu false
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: false,
        isWebOverride: true,
        baseUriOverride: Uri.parse('http://localhost:8080'),
      ),
      isFalse,
    );
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: false,
        isWebOverride: false,
      ),
      isFalse,
    );

    // Opt-in aktif pada web -> hanya loopback yang diizinkan
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: true,
        isWebOverride: true,
        baseUriOverride: Uri.parse('http://localhost:8080'),
      ),
      isTrue,
    );
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: true,
        isWebOverride: true,
        baseUriOverride: Uri.parse('http://127.0.0.1:8080'),
      ),
      isTrue,
    );
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: true,
        isWebOverride: true,
        baseUriOverride: Uri.parse('https://resto.example.com'),
      ),
      isFalse,
    );
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: true,
        isWebOverride: true,
        baseUriOverride: Uri.parse('http://192.168.1.50:8080'),
      ),
      isFalse,
    );

    // Opt-in aktif pada non-web lokal -> diizinkan
    expect(
      DemoLoginConfig.isPasswordAutofillEnabled(
        compileTimeOverride: true,
        isWebOverride: false,
      ),
      isTrue,
    );
  });

  testWidgets('mode demo lokal mengisi username & password seed, mendukung ganti akun, tanpa login otomatis', (tester) async {
    var loginCalls = 0;
    Map<String, dynamic>? submitted;
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/login')) {
          loginCalls++;
          submitted = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return _json({
            'token': 't',
            'user': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress', 'aktif': true},
          });
        }
        return _json({'message': 'x'}, 404);
      }),
    );

    const fixture = {
      'admin': 'admin123',
      'sari': 'kasir123',
      'rina': 'waitress123',
      'budi': 'waitress123',
    };

    final auth = AuthController(api);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthController>.value(
        value: auth,
        child: MaterialApp(
          home: LoginView(
            demoPasswordAutofillEnabled: true,
            demoPasswordLookup: (u) => fixture[u],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Demo lokal'), findsOneWidget);
    expect(
      find.text('Mode demo lokal aktif: mengetuk akun mengisi username dan password demo. Tekan Masuk untuk login.'),
      findsOneWidget,
    );

    final username = find.byType(TextField).first;
    final password = find.byType(TextField).last;

    // Pilih Admin -> isi username + password tanpa login otomatis
    await tester.tap(find.byKey(const Key('quick-login-admin')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(username).controller!.text, 'admin');
    expect(tester.widget<TextField>(password).controller!.text, 'admin123');
    expect(loginCalls, 0);

    // Tampilkan password lalu ganti akun -> password terganti & kembali tersembunyi
    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);

    await tester.tap(find.byKey(const Key('quick-login-rina')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(username).controller!.text, 'rina');
    expect(tester.widget<TextField>(password).controller!.text, 'waitress123');
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    expect(loginCalls, 0);

    // Baru login saat pengguna menekan Masuk
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(loginCalls, 1);
    expect(submitted, {'username': 'rina', 'password': 'waitress123'});
    expect(auth.sudahLogin, isTrue);
  });

  testWidgets('dashboard admin tetap tampil walau angka dari server berupa teks (MariaDB SUM)', (tester) async {
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/login')) {
          return _json({'token': 't', 'user': {'id': 1, 'nama': 'Administrator', 'username': 'admin', 'role': 'admin', 'aktif': true}});
        }
        if (p.endsWith('/dashboard')) {
          return _json({
            'role': 'admin', 'pendapatan_hari_ini': 55000, 'jumlah_transaksi': 1,
            'menu_terlaris': [{'nama_menu': 'Cappuccino', 'terjual': '2'}],
            'performa_waitress': [{'nama': 'Rina', 'transaksi': 1, 'total': '55000'}],
          });
        }
        return _json({'message': 'x'}, 404);
      }),
    );
    await tester.pumpWidget(AplikasiCoffeeShop(api: api));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'admin');
    await tester.enterText(find.byType(TextField).last, 'admin123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Dashboard Admin'), findsOneWidget);
    expect(find.text('Rina'), findsOneWidget);
    expect(find.text('Rp 55.000'), findsWidgets);
  });

  testWidgets('kartu bonus waitress menampilkan angka & aturan dari server', (tester) async {
    const aturan = [
      {'dari': 1, 'sampai': 5, 'persen': 1},
      {'dari': 6, 'sampai': 10, 'persen': 2},
      {'dari': 11, 'sampai': null, 'persen': 3},
    ];
    expect(teksAturanBonus(aturan), 'ke-1-5: 1% · ke-6-10: 2% · ke-11 dst: 3%');
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: KartuBonus({
          'pesanan_disajikan': 5, 'nilai_pesanan': '50000', 'bonus': 500, 'pesanan_berikutnya_ke': 6,
          'persen_berikutnya': 2, 'tier_berikutnya': {'mulai_pesanan_ke': 11, 'persen': 3},
          'aturan': aturan, 'keterangan': 'Angka ini estimasi.',
        }),
      ),
    ));
    expect(find.text('Estimasi bonus: Rp 500'), findsOneWidget);
    expect(find.text('5 pesanan diantar, nilai Rp 50.000'), findsOneWidget);
    expect(find.text('Pesanan berikutnya (ke-6): 2% · mulai ke-11: 3%'), findsOneWidget);
    expect(find.textContaining('ke-11 dst: 3%'), findsOneWidget);
  });
}
