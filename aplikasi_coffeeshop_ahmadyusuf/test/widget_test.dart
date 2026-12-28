import 'dart:convert';

import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/pesanan_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/pesanan.dart';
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
    await tester.pump(const Duration(seconds: 6));
    expect(calls, 1);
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
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/login')) {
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

    final username = find.byType(TextField).first;
    final password = find.byType(TextField).last;
    await tester.tap(find.widgetWithText(ActionChip, 'Admin'));
    await tester.enterText(password, 'password akun sebelumnya');
    await tester.tap(find.widgetWithText(ActionChip, 'Kasir'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(username).controller!.text, 'sari');
    expect(tester.widget<TextField>(password).controller!.text, isEmpty);
    expect(tester.widget<TextField>(password).focusNode!.hasFocus, isTrue);

    await tester.enterText(password, 'kasir123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Kasir'), findsOneWidget);
    expect(find.text('Rp 120.000'), findsOneWidget);
    expect(find.textContaining('Tugaskan 2 pesanan baru'), findsOneWidget);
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
