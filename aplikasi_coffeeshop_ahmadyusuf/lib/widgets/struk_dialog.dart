import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../models/pesanan.dart';
import '../services/simpan_gambar.dart';
import '../ui.dart';
import 'format.dart';

typedef PengambilGambarStruk = Future<Uint8List?> Function(GlobalKey boundaryKey, double pixelRatio);

/// Menangkap widget di dalam [RepaintBoundary] sebagai bytes PNG.
Future<Uint8List?> tangkapStrukPng(GlobalKey boundaryKey, double pixelRatio) async {
  final renderObject = boundaryKey.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) return null;
  final image = await renderObject.toImage(pixelRatio: pixelRatio);
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Menampilkan struk pembayaran yang sudah dikonfirmasi beserta aksi simpan PNG.
Future<void> tampilkanStrukPembayaran(
  BuildContext context,
  Pesanan pesanan, {
  bool bisaSimpan = true,
  PenyimpanGambar? penyimpan,
  PengambilGambarStruk? pengambilGambar,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => StrukPembayaranDialog(
      pesanan: pesanan,
      bisaSimpan: bisaSimpan,
      penyimpan: penyimpan,
      pengambilGambar: pengambilGambar,
    ),
  );
}

class TombolLihatStruk extends StatelessWidget {
  const TombolLihatStruk({super.key, required this.pesanan});

  final Pesanan pesanan;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => tampilkanStrukPembayaran(context, pesanan, bisaSimpan: false),
      icon: const Icon(Icons.receipt_long_outlined),
      label: const Text('Lihat struk'),
    );
  }
}

/// Konten struk murni tanpa tombol modal — dipakai di layar dan saat diekspor ke PNG.
class StrukPembayaranCard extends StatelessWidget {
  const StrukPembayaranCard({super.key, required this.pesanan});

  final Pesanan pesanan;

  static const _warnaTeks = Color(0xFF1C1B1F);
  static const _warnaSekunder = Color(0xFF5D534B);
  static const _warnaKopi = Color(0xFF6F4E37);
  static const _warnaGaris = Color(0xFFE0D7CE);
  static const _warnaSukses = Color(0xFF2E7D32);
  static const _warnaLatarSukses = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    final p = pesanan;
    final waktu = p.waktuBayar ?? p.tanggal;
    return ColoredBox(
      color: Colors.white,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: _warnaTeks),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.local_cafe_outlined, size: 16, color: _warnaKopi),
                SizedBox(width: 6),
                Text(
                  'Aplikasi Coffee Shop',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _warnaKopi),
                ),
              ]),
              const SizedBox(height: 6),
              const Row(children: [
                Icon(Icons.check_circle, color: _warnaSukses, size: 24),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pembayaran Lunas',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _warnaTeks),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                '${p.kodePesanan} · Meja ${p.meja?.nomorMeja ?? '-'}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _warnaTeks),
              ),
              if (waktu != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    tanggalJam(waktu),
                    style: const TextStyle(fontSize: 12, color: _warnaSekunder),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  p.kasir != null
                      ? 'Waitress: ${p.waiter?.nama ?? '-'} · Kasir: ${p.kasir!.nama}'
                      : (p.tunaiOlehWaitress
                          ? 'Waitress: ${p.waiter?.nama ?? '-'} · Diterima waitress'
                          : 'Waitress: ${p.waiter?.nama ?? '-'} · Kasir: -'),
                  style: const TextStyle(fontSize: 12, color: _warnaSekunder),
                ),
              ),
              if ((p.namaPelanggan ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Pelanggan: ${p.namaPelanggan}',
                    style: const TextStyle(fontSize: 12, color: _warnaSekunder),
                  ),
                ),
              const Divider(height: 20, color: _warnaGaris),
              for (final d in p.detail)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${d.jumlah}× ${d.namaMenu}', style: const TextStyle(fontSize: 14, color: _warnaTeks)),
                            if ((d.catatan ?? '').isNotEmpty)
                              Text(d.catatan!, style: const TextStyle(fontSize: 12, color: _warnaSekunder)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(rupiah(d.subtotal), style: const TextStyle(fontSize: 14, color: _warnaTeks)),
                    ],
                  ),
                ),
              const Divider(height: 20, color: _warnaGaris),
              _baris('Metode', p.labelMetodeBayar),
              _baris('Total', rupiah(p.total)),
              _baris('Bayar', rupiah(p.bayar ?? 0)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                decoration: BoxDecoration(
                  color: _warnaLatarSukses,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(children: [
                  const Text(
                    'KEMBALIAN',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: _warnaSukses),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rupiah(p.kembalian ?? 0),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _warnaSukses),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _baris(String label, String nilai) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Text(label, style: const TextStyle(fontSize: 14, color: _warnaSekunder)),
          const Spacer(),
          Text(nilai, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _warnaTeks)),
        ]),
      );
}

/// Dialog struk untuk pelanggan dan kasir.
class StrukPembayaranDialog extends StatefulWidget {
  const StrukPembayaranDialog({
    super.key,
    required this.pesanan,
    this.bisaSimpan = true,
    this.penyimpan,
    this.pengambilGambar,
  });

  final Pesanan pesanan;
  final bool bisaSimpan;
  final PenyimpanGambar? penyimpan;
  final PengambilGambarStruk? pengambilGambar;

  @override
  State<StrukPembayaranDialog> createState() => _StrukPembayaranDialogState();
}

class _StrukPembayaranDialogState extends State<StrukPembayaranDialog> {
  final _strukKey = GlobalKey();
  bool _sedangSimpan = false;
  HasilSimpanGambar? _statusSimpan;

  Future<void> _simpanStruk() async {
    if (_sedangSimpan) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final pixelRatio = dpr.clamp(2.5, 3.0).toDouble();
    setState(() {
      _sedangSimpan = true;
      _statusSimpan = null;
    });

    HasilSimpanGambar hasil;
    try {
      // Beri kesempatan satu frame agar status "Menyimpan..." tergambar dan boundary selesai paint.
      if (widget.pengambilGambar == null) {
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted) return;
      final ambil = widget.pengambilGambar ?? tangkapStrukPng;
      final bytes = await ambil(_strukKey, pixelRatio);
      if (bytes == null || bytes.isEmpty) {
        hasil = const HasilSimpanGambar.gagal(
          'Gagal menangkap gambar struk. Coba lagi atau gunakan tangkapan layar.',
        );
      } else {
        final simpan = widget.penyimpan ?? simpanGambarPng;
        hasil = await simpan(bytes, namaFileStruk(widget.pesanan.kodePesanan));
      }
    } catch (_) {
      hasil = const HasilSimpanGambar.gagal(
        'Terjadi kendala saat menyimpan struk. Coba lagi atau gunakan tangkapan layar.',
      );
    }

    if (!mounted) return;
    setState(() {
      _sedangSimpan = false;
      _statusSimpan = hasil;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Border & sudut melengkung diletakkan di luar RepaintBoundary agar PNG memiliki latar putih utuh.
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFE0D7CE)),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: RepaintBoundary(
                  key: _strukKey,
                  child: StrukPembayaranCard(pesanan: widget.pesanan),
                ),
              ),
              if (_statusSimpan != null) ...[
                const SizedBox(height: 12),
                _StatusSimpanBanner(hasil: _statusSimpan!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (widget.bisaSimpan)
          OutlinedButton.icon(
            onPressed: _sedangSimpan ? null : _simpanStruk,
            icon: _sedangSimpan
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined, size: 18),
            label: Text(_sedangSimpan ? 'Menyimpan...' : 'Simpan struk'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Selesai'),
        ),
      ],
    );
  }
}

class _StatusSimpanBanner extends StatelessWidget {
  const _StatusSimpanBanner({required this.hasil});

  final HasilSimpanGambar hasil;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (Color latar, Color warna, IconData ikon) = switch (hasil.status) {
      StatusSimpanGambar.berhasil => (const Color(0xFFE8F5E9), const Color(0xFF2E7D32), Icons.check_circle_outline),
      StatusSimpanGambar.tidakDidukung => (const Color(0xFFFFF4E5), const Color(0xFF8D4F00), Icons.info_outline),
      StatusSimpanGambar.gagal => (tema.colorScheme.errorContainer, tema.colorScheme.onErrorContainer, Icons.error_outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 18, color: warna),
          const SizedBox(width: 8),
          Expanded(
            child: Text(hasil.pesan, style: TextStyle(fontSize: 12.5, color: warna)),
          ),
        ],
      ),
    );
  }
}
