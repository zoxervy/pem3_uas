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
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/api_service.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/cetak_struk.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/simpan_gambar.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/kasir/pembayaran_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/pelanggan/bayar_view.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/pelanggan/status_pesanan_view.dart';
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

  test('dokumen cetak memuat metode, total, dan rincian, serta meng-escape teks', () {
    final dokumen = htmlStruk(_contohPesananLunas());
    expect(dokumen, contains('Tunai'));
    expect(dokumen, contains('Rp 65.000'));
    expect(dokumen, contains('Less sugar'));
    expect(dokumen, contains('Rp 35.000'));
    expect(htmlStruk(const Pesanan(id: 1, kodePesanan: '<test>')), contains('&lt;test&gt;'));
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
}
