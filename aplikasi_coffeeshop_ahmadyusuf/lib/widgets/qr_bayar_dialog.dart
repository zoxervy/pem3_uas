import 'dart:async';

import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../controllers/pesanan_controller.dart';
import '../models/pesanan.dart';
import '../ui.dart';
import 'format.dart';
import 'tombol_cetak_struk.dart';

/// Alamat yang dibuka HP pelanggan saat memindai QR pembayaran.
String urlBayar(String kodeBayar) {
  final base = Uri.base;
  final origin = (base.scheme == 'http' || base.scheme == 'https') ? base.origin : '';
  return '$origin/?bayar=$kodeBayar';
}

/// Pilihan aksi saat dialog QR pembayaran waitress ditutup.
enum HasilQrBayar { tutup, terimaTunai }

/// Dialog di tablet waitress: QR pembayaran besar + menunggu sampai pelanggan membayar.
Future<HasilQrBayar?> tampilkanQrBayar(BuildContext context, Pesanan pesanan) {
  return showDialog<HasilQrBayar>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _QrBayarDialog(pesanan: pesanan),
  );
}

class _QrBayarDialog extends StatefulWidget {
  const _QrBayarDialog({required this.pesanan});

  final Pesanan pesanan;

  @override
  State<_QrBayarDialog> createState() => _QrBayarDialogState();
}

class _QrBayarDialogState extends State<_QrBayarDialog> {
  Timer? _timer;
  Pesanan? _pesananAkhir;

  @override
  void initState() {
    super.initState();
    // cek status tiap 3 detik sampai pembayaran selesai atau pesanan batal
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _cek());
  }

  Future<void> _cek() async {
    final p = await context.read<PesananController>().ambilDetail(widget.pesanan.id, segarkan: true);
    if (!mounted || _pesananAkhir != null || p == null) return;
    if (p.sudahDibayar || p.status == 'batal') {
      _timer?.cancel();
      setState(() => _pesananAkhir = p);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pesanan;
    final kode = p.kodeBayar;
    final akhir = _pesananAkhir;
    return AlertDialog(
      title: Text('Meja ${p.meja?.nomorMeja ?? '-'} · ${rupiah(p.total)}'),
      content: SizedBox(
        width: 300,
        child: akhir?.status == 'batal'
            ? const Text('Pesanan dibatalkan. QR pembayaran tidak berlaku lagi.', textAlign: TextAlign.center)
            : akhir != null
            ? const Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.check_circle, size: 96, color: Color(0xFF2E7D32)),
                SizedBox(height: 8),
                Text('Pembayaran diterima', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                Text('Cetak struk untuk diberikan ke pelanggan.', textAlign: TextAlign.center),
              ])
            : Column(mainAxisSize: MainAxisSize.min, children: [
                if (kode == null)
                  const Text('Kode pembayaran belum tersedia.')
                else
                  Semantics(
                    label: 'QR pembayaran meja ${p.meja?.nomorMeja ?? ''}',
                    child: QrImageView(data: urlBayar(kode), size: 240, backgroundColor: Colors.white),
                  ),
                const SizedBox(height: 8),
                const Text('Minta pelanggan memindai QR ini untuk membayar.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 8),
                  Text('Menunggu pembayaran...', style: TextStyle(fontSize: 13)),
                ]),
              ]),
      ),
      actions: [
        if (akhir == null)
          FilledButton.tonalIcon(
            onPressed: () {
              _timer?.cancel();
              Navigator.pop(context, HasilQrBayar.terimaTunai);
            },
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Terima tunai'),
          ),
        if (akhir != null && akhir.sudahDibayar) TombolCetakStruk(pesanan: akhir),
        TextButton(
          onPressed: () => Navigator.pop(context, HasilQrBayar.tutup),
          child: Text(akhir == null ? 'Tutup' : 'Selesai'),
        ),
      ],
    );
  }
}
