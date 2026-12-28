import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/pembayaran_controller.dart';
import '../../controllers/pesanan_controller.dart';
import '../../models/pesanan.dart';
import '../../services/cetak_struk.dart';
import '../../ui.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/format.dart';
import '../../widgets/state_views.dart';
import '../../widgets/struk_dialog.dart';
import '../../widgets/tombol_cetak_struk.dart';

/// Halaman pembayaran tunai (dipakai kasir dan waitress bertugas):
/// rincian pesanan, input uang bayar, kembalian, konfirmasi.
class PembayaranView extends StatefulWidget {
  const PembayaranView({
    super.key,
    required this.pesanan,
    this.untukWaitress,
    this.pencetakStruk,
  });

  final Pesanan pesanan;

  /// Override peran untuk pengujian; bila null dibaca dari [AuthController].
  final bool? untukWaitress;

  /// Override fungsi cetak struk untuk pengujian; default [cetakStruk].
  final Future<bool> Function(Pesanan)? pencetakStruk;

  @override
  State<PembayaranView> createState() => _PembayaranViewState();
}

class _PembayaranViewState extends State<PembayaranView> {
  final _bayar = TextEditingController();
  bool _sedangProses = false;

  int get _nilaiBayar => int.tryParse(_bayar.text) ?? 0;

  bool _apakahWaitress(BuildContext context) {
    if (widget.untukWaitress != null) return widget.untukWaitress!;
    try {
      return context.read<AuthController>().user?.isWaitress() ?? false;
    } on ProviderNotFoundException {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    setelahBuild(() {
      context.read<PembayaranController>().bersihkanError();
      context.read<PesananController>().ambilDetail(widget.pesanan.id, segarkan: true);
    });
  }

  @override
  void dispose() {
    _bayar.dispose();
    super.dispose();
  }

  void _isi(int nilai) => setState(() => _bayar.text = '$nilai');

  Future<void> _konfirmasi(Pesanan p) async {
    if (_sedangProses) return;
    setState(() => _sedangProses = true);
    final pay = context.read<PembayaranController>();
    final pesananCtrl = context.read<PesananController>();
    final waitress = _apakahWaitress(context);

    final hasil = await pay.konfirmasi(p, _nilaiBayar);
    if (!mounted) return;
    if (hasil == null) {
      setState(() => _sedangProses = false);
      return; // pesan error tampil di banner
    }

    pesananCtrl.detailCache[hasil.id] = hasil;
    if (waitress) {
      final cetak = widget.pencetakStruk ?? cetakStruk;
      final terbuka = await cetak(hasil);
      if (!mounted) return;
      final kembalian = hasil.kembalian ?? 0;
      if (terbuka) {
        snack(
          context,
          kembalian > 0
              ? 'Pembayaran tunai diterima · Kembalian ${rupiah(kembalian)}.'
              : 'Pembayaran tunai diterima.',
        );
      } else {
        snack(
          context,
          'Pembayaran tunai diterima, tapi dialog cetak tidak bisa dibuka. Cetak ulang dari Tugas Saya.',
          error: true,
        );
      }
      Navigator.pop(context, true);
      return;
    }

    setState(() => _sedangProses = false);
    await tampilkanStrukPembayaran(context, hasil);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final pay = context.watch<PembayaranController>();
    // pakai detail terbaru (dengan item) kalau sudah dimuat
    final p = context.watch<PesananController>().detailCache[widget.pesanan.id] ?? widget.pesanan;
    final waitress = _apakahWaitress(context);
    final bisaBayar = p.status == 'menunggu_pembayaran';
    final sibuk = pay.loading || _sedangProses;
    final kembalian = _nilaiBayar - p.total;
    final cukup = _nilaiBayar >= p.total && p.total > 0;
    final cepat = <int>{p.total, 50000, 100000, 150000, 200000}.where((n) => n >= p.total).toList()..sort();

    return Scaffold(
      appBar: AppBar(title: Text('Pembayaran · Meja ${p.meja?.nomorMeja ?? '-'}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.kodePesanan, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text('Waitress: ${p.waiter?.nama ?? '-'} · ${tanggalJam(p.tanggal)}',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                  if ((p.namaPelanggan ?? '').isNotEmpty) Text('Pelanggan: ${p.namaPelanggan}'),
                  const Divider(height: 24),
                  if (p.detail.isEmpty)
                    const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator()))
                  else
                    for (final d in p.detail)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${d.jumlah}× ${d.namaMenu}'),
                              if ((d.catatan ?? '').isNotEmpty)
                                Text(d.catatan!, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                            ]),
                          ),
                          Text(rupiah(d.subtotal)),
                        ]),
                      ),
                  const Divider(height: 24),
                  Row(children: [
                    const Text('Total tagihan', style: TextStyle(fontSize: 16)),
                    const Spacer(),
                    Text(rupiah(p.total),
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            if (!bisaBayar) ...[
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      p.sudahDibayar
                          ? 'Pesanan ini sudah lunas (${p.labelMetodeBayar}).'
                          : (p.status == 'batal'
                              ? 'Pesanan ini sudah dibatalkan.'
                              : 'Pesanan ini tidak sedang menunggu pembayaran.'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (waitress && p.sudahDibayar) ...[
                      const SizedBox(height: 10),
                      TombolCetakStruk(pesanan: p),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 12),
            ],
            ErrorBanner(pay.error),
            TextField(
              controller: _bayar,
              enabled: bisaBayar && !sibuk,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(labelText: 'Uang bayar', prefixText: 'Rp '),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in cepat)
                ActionChip(
                  label: Text(n == p.total ? 'Uang pas' : rupiah(n)),
                  onPressed: (bisaBayar && !sibuk) ? () => _isi(n) : null,
                ),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (cukup ? const Color(0xFF2E7D32) : Theme.of(context).colorScheme.outline).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(children: [
                Text(_nilaiBayar == 0 ? 'Kembalian' : (cukup ? 'Kembalian' : 'Kurang')),
                const Spacer(),
                Text(_nilaiBayar == 0 ? '-' : rupiah(kembalian.abs()),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: _nilaiBayar == 0 ? null : (cukup ? const Color(0xFF2E7D32) : Theme.of(context).colorScheme.error))),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: (sibuk || !cukup || !bisaBayar) ? null : () => _konfirmasi(p),
              icon: sibuk
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_circle_outline),
              label: const Text('Konfirmasi Pembayaran'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            if (waitress && bisaBayar)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Setelah dikonfirmasi, dialog cetak struk akan langsung dibuka.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
