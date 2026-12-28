import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/pembayaran_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/pelanggan_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/pesanan_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/detail_pesanan.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/meja.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/pesanan.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/models/user.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/routes.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/api_service.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/cetak_struk.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/simpan_gambar.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/kasir/pembayaran_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/pelanggan/bayar_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/pelanggan/status_pesanan_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/waitress/tugas_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/widgets/qr_bayar_dialog.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/widgets/struk_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _pngSignature = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

Pesanan _contohPesananLunas() => Pesanan(
      id: 12,
      kodePesanan: 'ORD-20261228-007',
      mejaId: 3,
      status: 'lunas',
      metodeBayar: 'tunai',
      namaPelanggan: 'Budi',
      waktuBayar: DateTime(2026, 12, 28, 14, 30),
      total: 65000,
      bayar: 100000,
      kembalian: 35000,
      meja: const Meja(id: 3, nomorMeja: '3', status: 'terisi'),
      waiter: const User(id: 2, nama: 'Rina', username: 'rina', role: 'waitress'),
      kasir: const User(id: 4, nama: 'Sari', username: 'sari', role: 'kasir'),
      detail: const [
        DetailPesanan(
          id: 1,
          pesananId: 12,
          menuId: 1,
          jumlah: 2,
          hargaSatuan: 25000,
          subtotal: 50000,
          namaMenu: 'Cappuccino',
          catatan: 'Less sugar',
        ),
        DetailPesanan(
          id: 2,
          pesananId: 12,
          menuId: 2,
          jumlah: 1,
          hargaSatuan: 15000,
          subtotal: 15000,
          namaMenu: 'Croissant',
        ),
      ],
    );

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  for (final (metode, halaman) in <(String, Widget)>[
    ('tunai', const StatusPesananView(token: 'token-uji')),
    ('qris', const BayarView(kodeBayar: 'kode-uji')),
  ]) {
    testWidgets('pelanggan melihat struk $metode hanya setelah lunas, tanpa unduhan PNG', (tester) async {
      var lunas = false;
      final pelanggan = PelangganController(ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async {
          if (req.method == 'POST') lunas = true;
          return _json({
            'id': 12,
            'status': lunas ? 'lunas' : 'menunggu_pembayaran',
            'metode_bayar': lunas ? metode : null,
            'total': 65000,
            'bayar': lunas ? 65000 : null,
          });
        }),
      ));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: pelanggan,
        child: MaterialApp(home: halaman),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Lihat struk'), findsNothing);
      if (metode == 'tunai') {
        lunas = true;
        await tester.pump(const Duration(seconds: 4));
      } else {
        await tester.tap(find.text('Bayar Rp 65.000'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat struk'));
      await tester.pumpAndSettle();
      expect(find.text('Pembayaran Lunas'), findsOneWidget);
      expect(find.text('Simpan struk'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      pelanggan.dispose();
    });
  }

  test('dokumen cetak memuat metode, total, atribusi, dan rincian, serta meng-escape teks', () {
    final dokumen = htmlStruk(_contohPesananLunas());
    expect(dokumen, contains('Tunai'));
    expect(dokumen, contains('Rp 65.000'));
    expect(dokumen, contains('Less sugar'));
    expect(dokumen, contains('Rp 35.000'));
    expect(dokumen, contains('Waitress: Rina · Kasir: Sari'));
    expect(htmlStruk(const Pesanan(id: 1, kodePesanan: '<test>')), contains('&lt;test&gt;'));

    final tunaiWaitress = Pesanan(
      id: 13,
      kodePesanan: 'ORD-20261228-008',
      status: 'lunas',
      metodeBayar: 'tunai',
      total: 50000,
      bayar: 100000,
      kembalian: 50000,
      waiter: const User(id: 2, nama: 'Rina', username: 'rina', role: 'waitress'),
    );
    expect(tunaiWaitress.tunaiOlehWaitress, isTrue);
    final dokumenWaitress = htmlStruk(tunaiWaitress);
    expect(dokumenWaitress, contains('Waitress: Rina · Diterima waitress'));
    expect(dokumenWaitress, isNot(contains('Kasir:')));
  });

  group('namaFileStruk & simpanGambarPng', () {
    test('namaFileStruk membersihkan karakter tidak aman dan punya fallback', () {
      expect(namaFileStruk('ORD-20261228-007'), 'struk-ORD-20261228-007.png');
      expect(namaFileStruk(' ORD / 01#2 '), 'struk-ORD-01-2.png');
      expect(namaFileStruk('   '), 'struk-pesanan.png');
      expect(namaFileStruk('///'), 'struk-pesanan.png');
    });

    test('simpanGambarPng menolak bytes kosong', () async {
      final hasil = await simpanGambarPng(Uint8List(0), 'struk.png');
      expect(hasil.status, StatusSimpanGambar.gagal);
      expect(hasil.pesan, contains('kosong'));
    });

    test('simpanGambarPng di platform non-web memberi pesan tidak didukung yang jelas', () async {
      final hasil = await simpanGambarPng(Uint8List.fromList(_pngSignature), 'struk.png');
      expect(hasil.status, StatusSimpanGambar.tidakDidukung);
      expect(hasil.pesan, contains('tangkapan layar'));
    });
  });

  group('StrukPembayaranDialog', () {
    testWidgets('menangkap hanya konten struk sebagai PNG valid tanpa tombol modal', (tester) async {
      GlobalKey? capturedKey;
      double? capturedRatio;
      Uint8List? bytesTersimpan;
      String? namaFileTersimpan;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => tampilkanStrukPembayaran(
                context,
                _contohPesananLunas(),
                pengambilGambar: (key, pixelRatio) async {
                  capturedKey = key;
                  capturedRatio = pixelRatio;
                  return Uint8List.fromList(_pngSignature);
                },
                penyimpan: (bytes, namaFile) async {
                  bytesTersimpan = bytes;
                  namaFileTersimpan = namaFile;
                  return HasilSimpanGambar.berhasil('Struk disimpan sebagai $namaFile.');
                },
              ),
              child: const Text('Buka struk'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Buka struk'));
      await tester.pumpAndSettle();

      // Pastikan tombol modal berada di luar RepaintBoundary yang membungkus kartu struk.
      final boundaryFinder = find.ancestor(
        of: find.byType(StrukPembayaranCard),
        matching: find.byType(RepaintBoundary),
      );
      expect(boundaryFinder, findsAtLeastNWidgets(1));
      final strukBoundary = boundaryFinder.first;
      expect(find.descendant(of: strukBoundary, matching: find.text('Pembayaran Lunas')), findsOneWidget);
      expect(find.descendant(of: strukBoundary, matching: find.text('2× Cappuccino')), findsOneWidget);
      expect(find.descendant(of: strukBoundary, matching: find.text('Less sugar')), findsOneWidget);
      expect(find.descendant(of: strukBoundary, matching: find.text('Simpan struk')), findsNothing);
      expect(find.descendant(of: strukBoundary, matching: find.text('Selesai')), findsNothing);

      final cardSize = tester.getSize(find.byType(StrukPembayaranCard));
      final dialogSize = tester.getSize(find.byType(AlertDialog));
      expect(cardSize.height, lessThan(dialogSize.height));

      await tester.tap(find.text('Simpan struk'));
      await tester.pumpAndSettle();

      expect(capturedKey, isNotNull);
      expect(capturedRatio, inInclusiveRange(2.5, 3.0));
      expect(namaFileTersimpan, 'struk-ORD-20261228-007.png');
      expect(bytesTersimpan, _pngSignature);

      // Verifikasi penangkapan PNG nyata dari RepaintBoundary yang sama (hanya ukuran kartu struk).
      final pngNyata = await tester.runAsync(() => tangkapStrukPng(capturedKey!, capturedRatio!));
      expect(pngNyata, isNotNull);
      expect(pngNyata!.length, greaterThan(200));
      expect(pngNyata.sublist(0, 8), _pngSignature);

      // Baca dimensi IHDR PNG (big-endian uint32 di byte 16..23) dan pastikan sesuai ukuran kartu struk saja.
      final bd = ByteData.sublistView(pngNyata);
      final pngWidth = bd.getUint32(16);
      final pngHeight = bd.getUint32(20);
      expect(pngWidth, closeTo(cardSize.width * capturedRatio!, 4));
      expect(pngHeight, closeTo(cardSize.height * capturedRatio!, 4));

      // Pesan sukses tampil di luar RepaintBoundary.
      expect(find.text('Struk disimpan sebagai struk-ORD-20261228-007.png.'), findsOneWidget);
      expect(
        find.descendant(
          of: strukBoundary,
          matching: find.text('Struk disimpan sebagai struk-ORD-20261228-007.png.'),
        ),
        findsNothing,
      );
    });

    testWidgets('mencegah simpan ganda selama proses tangkap gambar berlangsung', (tester) async {
      final tundaTangkap = Completer<Uint8List?>();
      var jumlahTangkap = 0;
      var jumlahSimpan = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StrukPembayaranDialog(
            pesanan: _contohPesananLunas(),
            pengambilGambar: (_, _) {
              jumlahTangkap++;
              return tundaTangkap.future;
            },
            penyimpan: (_, namaFile) async {
              jumlahSimpan++;
              return HasilSimpanGambar.berhasil('Struk disimpan sebagai $namaFile.');
            },
          ),
        ),
      ));

      await tester.tap(find.text('Simpan struk'));
      await tester.pump();

      expect(find.text('Menyimpan...'), findsOneWidget);
      expect(jumlahTangkap, 1);

      // Tap kedua saat masih menyimpan tidak memicu tangkap/simpan ulang.
      await tester.tap(find.text('Menyimpan...'), warnIfMissed: false);
      await tester.pump();
      expect(jumlahTangkap, 1);
      expect(jumlahSimpan, 0);

      tundaTangkap.complete(Uint8List.fromList(_pngSignature));
      await tester.pumpAndSettle();

      expect(jumlahSimpan, 1);
      expect(find.text('Simpan struk'), findsOneWidget);
      expect(find.text('Struk disimpan sebagai struk-ORD-20261228-007.png.'), findsOneWidget);
    });

    testWidgets('menampilkan pesan yang jelas saat platform tidak didukung atau tangkap gambar gagal', (tester) async {
      // Kasus 1: tidak didukung
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StrukPembayaranDialog(
            pesanan: _contohPesananLunas(),
            pengambilGambar: (_, _) async => Uint8List.fromList(_pngSignature),
            penyimpan: (_, _) async => const HasilSimpanGambar.tidakDidukung(),
          ),
        ),
      ));

      await tester.tap(find.text('Simpan struk'));
      await tester.pumpAndSettle();
      expect(find.textContaining('hanya didukung di browser web'), findsOneWidget);

      // Kasus 2: gagal tangkap gambar
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StrukPembayaranDialog(
            pesanan: _contohPesananLunas(),
            pengambilGambar: (_, _) async => null,
            penyimpan: (_, _) async => const HasilSimpanGambar.berhasil(),
          ),
        ),
      ));

      await tester.tap(find.text('Simpan struk'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Gagal menangkap gambar struk'), findsOneWidget);
    });
  });

  group('Alur PembayaranView kasir', () {
    testWidgets('konfirmasi pembayaran membuka struk dengan tombol Simpan struk dan Selesai menutup halaman',
        (tester) async {
      final pesananAwal = Pesanan.fromJson({
        'id': 12,
        'kode_pesanan': 'ORD-20261228-007',
        'meja_id': 3,
        'status': 'menunggu_pembayaran',
        'total': 50000,
        'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
        'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
        'detail': [
          {
            'id': 1,
            'pesanan_id': 12,
            'menu_id': 1,
            'jumlah': 2,
            'harga_satuan': 25000,
            'subtotal': 50000,
            'menu': {'nama_menu': 'Cappuccino'},
          },
        ],
      });

      final api = ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path.endsWith('/pesanan/12')) {
            return _json({
              'id': 12,
              'kode_pesanan': 'ORD-20261228-007',
              'meja_id': 3,
              'status': 'menunggu_pembayaran',
              'total': 50000,
              'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
              'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
              'detail': [
                {
                  'id': 1,
                  'pesanan_id': 12,
                  'menu_id': 1,
                  'jumlah': 2,
                  'harga_satuan': 25000,
                  'subtotal': 50000,
                  'menu': {'nama_menu': 'Cappuccino'},
                },
              ],
            });
          }
          if (req.method == 'POST' && req.url.path.endsWith('/pesanan/12/bayar')) {
            return _json({
              'id': 12,
              'kode_pesanan': 'ORD-20261228-007',
              'meja_id': 3,
              'status': 'lunas',
              'metode_bayar': 'tunai',
              'total': 50000,
              'bayar': 100000,
              'kembalian': 50000,
              'waktu_bayar': '2026-12-28T07:30:00.000000Z',
              'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
              'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
              'kasir': {'id': 4, 'nama': 'Sari', 'username': 'sari', 'role': 'kasir'},
              'detail': [
                {
                  'id': 1,
                  'pesanan_id': 12,
                  'menu_id': 1,
                  'jumlah': 2,
                  'harga_satuan': 25000,
                  'subtotal': 50000,
                  'menu': {'nama_menu': 'Cappuccino'},
                },
              ],
            });
          }
          return _json({'message': 'not found'}, 404);
        }),
      );

      bool? hasilPop;
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => PembayaranController(api)),
          ChangeNotifierProvider(create: (_) => PesananController(api)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  hasilPop = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => PembayaranView(pesanan: pesananAwal)),
                  );
                },
                child: const Text('Buka pembayaran'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Buka pembayaran'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ActionChip, 'Rp 100.000'));
      await tester.pump();
      await tester.tap(find.text('Konfirmasi Pembayaran'));
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran Lunas'), findsOneWidget);
      expect(find.text('Simpan struk'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget);
      expect(find.text('ORD-20261228-007 · Meja 3'), findsOneWidget);
      expect(find.text('KEMBALIAN'), findsOneWidget);

      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran Lunas'), findsNothing);
      expect(find.text('Buka pembayaran'), findsOneWidget);
      expect(hasilPop, isTrue);
    });
  });

  group('Alur tunai langsung di Waitress', () {
    test('akses route pembayaran mengizinkan kasir & waitress, menolak admin', () {
      expect(AppRoutes.boleh(AppRoutes.pembayaran, 'waitress'), isTrue);
      expect(AppRoutes.boleh(AppRoutes.pembayaran, 'kasir'), isTrue);
      expect(AppRoutes.boleh(AppRoutes.pembayaran, 'admin'), isFalse);
      expect(AppRoutes.boleh(AppRoutes.pesananMasuk, 'waitress'), isFalse);
    });

    testWidgets('konfirmasi tunai waitress langsung cetak struk browser tanpa dialog PNG dan kembali',
        (tester) async {
      final pesananAwal = Pesanan.fromJson({
        'id': 20,
        'kode_pesanan': 'ORD-20261228-020',
        'meja_id': 3,
        'waiter_id': 2,
        'status': 'menunggu_pembayaran',
        'total': 50000,
        'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
        'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
        'detail': [
          {
            'id': 1,
            'pesanan_id': 20,
            'menu_id': 1,
            'jumlah': 2,
            'harga_satuan': 25000,
            'subtotal': 50000,
            'menu': {'nama_menu': 'Cappuccino'},
          },
        ],
      });

      final api = ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async {
          if (req.method == 'GET' && req.url.path.endsWith('/pesanan/20')) {
            return _json({
              'id': 20,
              'kode_pesanan': 'ORD-20261228-020',
              'meja_id': 3,
              'waiter_id': 2,
              'status': 'menunggu_pembayaran',
              'total': 50000,
              'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
              'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
              'detail': [
                {
                  'id': 1,
                  'pesanan_id': 20,
                  'menu_id': 1,
                  'jumlah': 2,
                  'harga_satuan': 25000,
                  'subtotal': 50000,
                  'menu': {'nama_menu': 'Cappuccino'},
                },
              ],
            });
          }
          if (req.method == 'POST' && req.url.path.endsWith('/pesanan/20/bayar')) {
            expect(jsonDecode(req.body), {'bayar': 100000});
            return _json({
              'id': 20,
              'kode_pesanan': 'ORD-20261228-020',
              'meja_id': 3,
              'waiter_id': 2,
              'kasir_id': null,
              'status': 'lunas',
              'metode_bayar': 'tunai',
              'total': 50000,
              'bayar': 100000,
              'kembalian': 50000,
              'waktu_bayar': '2026-12-28T07:30:00.000000Z',
              'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
              'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
              'kasir': null,
              'detail': [
                {
                  'id': 1,
                  'pesanan_id': 20,
                  'menu_id': 1,
                  'jumlah': 2,
                  'harga_satuan': 25000,
                  'subtotal': 50000,
                  'menu': {'nama_menu': 'Cappuccino'},
                },
              ],
            });
          }
          return _json({'message': 'not found'}, 404);
        }),
      );

      Pesanan? tercetak;
      bool? hasilPop;
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => PembayaranController(api)),
          ChangeNotifierProvider(create: (_) => PesananController(api)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  hasilPop = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PembayaranView(
                        pesanan: pesananAwal,
                        untukWaitress: true,
                        pencetakStruk: (p) async {
                          tercetak = p;
                          return true;
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Buka tunai waitress'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Buka tunai waitress'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ActionChip, 'Rp 100.000'));
      await tester.pump();
      await tester.tap(find.text('Konfirmasi Pembayaran'));
      await tester.pumpAndSettle();

      expect(tercetak, isNotNull);
      expect(tercetak!.status, 'lunas');
      expect(tercetak!.tunaiOlehWaitress, isTrue);
      expect(tercetak!.kembalian, 50000);
      expect(find.text('Simpan struk'), findsNothing);
      expect(find.text('Buka tunai waitress'), findsOneWidget);
      expect(find.textContaining('Kembalian Rp 50.000'), findsOneWidget);
      expect(hasilPop, isTrue);
    });

    testWidgets('dialog QR waitress menutup bersih saat pilih Terima tunai (tanpa dialog bertumpuk)',
        (tester) async {
      final api = ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async => _json({'id': 7, 'status': 'menunggu_pembayaran'})),
      );
      HasilQrBayar? hasil;
      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => PesananController(api),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                hasil = await tampilkanQrBayar(
                  context,
                  const Pesanan(id: 7, status: 'menunggu_pembayaran', kodeBayar: 'kode-qr-7', total: 30000),
                );
              },
              child: const Text('Buka QR'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Buka QR'));
      await tester.pump();
      expect(find.text('Terima tunai'), findsOneWidget);

      await tester.tap(find.text('Terima tunai'));
      await tester.pumpAndSettle();
      expect(hasil, HasilQrBayar.terimaTunai);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('TugasView menampilkan Terima tunai untuk menunggu_pembayaran dan tombol cetak ulang untuk lunas',
        (tester) async {
      Pesanan? dikirimKePembayaran;
      final api = ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async {
          if (req.url.path.endsWith('/pesanan')) {
            return _json([
              {
                'id': 31,
                'kode_pesanan': 'ORD-31',
                'meja_id': 1,
                'waiter_id': 2,
                'status': 'menunggu_pembayaran',
                'kode_bayar': 'qr31',
                'total': 30000,
                'meja': {'id': 1, 'nomor_meja': '1', 'status': 'terisi'},
                'detail': [],
              },
              {
                'id': 32,
                'kode_pesanan': 'ORD-32',
                'meja_id': 2,
                'waiter_id': 2,
                'status': 'lunas',
                'metode_bayar': 'tunai',
                'total': 25000,
                'bayar': 25000,
                'kembalian': 0,
                'meja': {'id': 2, 'nomor_meja': '2', 'status': 'terisi'},
                'detail': [],
              },
            ]);
          }
          return _json({'message': 'not found'}, 404);
        }),
      );

      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => PesananController(api),
        child: MaterialApp(
          home: const TugasView(),
          onGenerateRoute: (settings) {
            if (settings.name == AppRoutes.pembayaran) {
              dikirimKePembayaran = settings.arguments as Pesanan?;
              return MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('Halaman Pembayaran Mock')),
              );
            }
            return null;
          },
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Tampilkan QR bayar'), findsOneWidget);
      expect(find.text('Terima tunai'), findsOneWidget);
      expect(find.text('Verifikasi & cetak struk'), findsOneWidget);
      expect(find.text('Sudah diantar'), findsOneWidget);

      await tester.tap(find.text('Terima tunai'));
      await tester.pumpAndSettle();
      expect(dikirimKePembayaran?.id, 31);
      expect(find.text('Halaman Pembayaran Mock'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('gagal cetak saat konfirmasi tunai waitress tetap kembali dengan pesan fallback cetak ulang',
        (tester) async {
      final pesananAwal = Pesanan.fromJson({
        'id': 21,
        'kode_pesanan': 'ORD-20261228-021',
        'meja_id': 3,
        'waiter_id': 2,
        'status': 'menunggu_pembayaran',
        'total': 25000,
        'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
        'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
        'detail': [
          {
            'id': 1,
            'pesanan_id': 21,
            'menu_id': 1,
            'jumlah': 1,
            'harga_satuan': 25000,
            'subtotal': 25000,
            'menu': {'nama_menu': 'Cappuccino'},
          },
        ],
      });

      final api = ApiService(
        baseUrl: 'http://test/api',
        client: MockClient((req) async {
          if (req.method == 'GET') {
            return _json({
              'id': 21,
              'kode_pesanan': 'ORD-20261228-021',
              'meja_id': 3,
              'waiter_id': 2,
              'status': 'menunggu_pembayaran',
              'total': 25000,
              'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
              'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
              'detail': [
                {
                  'id': 1,
                  'pesanan_id': 21,
                  'menu_id': 1,
                  'jumlah': 1,
                  'harga_satuan': 25000,
                  'subtotal': 25000,
                  'menu': {'nama_menu': 'Cappuccino'},
                },
              ],
            });
          }
          return _json({
            'id': 21,
            'kode_pesanan': 'ORD-20261228-021',
            'meja_id': 3,
            'waiter_id': 2,
            'kasir_id': null,
            'status': 'lunas',
            'metode_bayar': 'tunai',
            'total': 25000,
            'bayar': 25000,
            'kembalian': 0,
            'meja': {'id': 3, 'nomor_meja': '3', 'status': 'terisi'},
            'waiter': {'id': 2, 'nama': 'Rina', 'username': 'rina', 'role': 'waitress'},
            'kasir': null,
            'detail': [],
          });
        }),
      );

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => PembayaranController(api)),
          ChangeNotifierProvider(create: (_) => PesananController(api)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PembayaranView(
                      pesanan: pesananAwal,
                      untukWaitress: true,
                      pencetakStruk: (_) async => false,
                    ),
                  ),
                ),
                child: const Text('Buka tunai gagal cetak'),
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Buka tunai gagal cetak'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ActionChip, 'Uang pas'));
      await tester.pump();
      await tester.tap(find.text('Konfirmasi Pembayaran'));
      await tester.pumpAndSettle();

      expect(find.text('Buka tunai gagal cetak'), findsOneWidget);
      expect(find.textContaining('Cetak ulang dari Tugas Saya'), findsOneWidget);
    });

    testWidgets('StrukPembayaranCard menampilkan atribusi diterima waitress tanpa menyiratkan kasir',
        (tester) async {
      final p = Pesanan(
        id: 22,
        kodePesanan: 'ORD-20261228-022',
        status: 'lunas',
        metodeBayar: 'tunai',
        total: 25000,
        bayar: 50000,
        kembalian: 25000,
        meja: const Meja(id: 2, nomorMeja: '2', status: 'terisi'),
        waiter: const User(id: 2, nama: 'Rina', username: 'rina', role: 'waitress'),
      );
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: StrukPembayaranCard(pesanan: p))));
      expect(find.text('Waitress: Rina · Diterima waitress'), findsOneWidget);
      expect(find.textContaining('Kasir: Rina'), findsNothing);
    });
  });
}
