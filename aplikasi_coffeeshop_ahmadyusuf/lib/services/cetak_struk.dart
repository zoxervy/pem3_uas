import 'dart:convert';

import '../models/pesanan.dart';
import '../widgets/format.dart';
import 'cetak_struk_stub.dart'
    if (dart.library.js_interop) 'cetak_struk_web.dart'
    as platform;

Future<bool> cetakStruk(Pesanan pesanan) async {
  if (!pesanan.sudahDibayar) return false;
  return platform.bukaDialogCetak(htmlStruk(pesanan));
}

String htmlStruk(Pesanan p) {
  const html = HtmlEscape();
  final kode = html.convert(p.kodePesanan);
  final meja = html.convert(p.meja?.nomorMeja ?? '-');
  final waiter = p.waiter?.nama;
  final kasir = p.kasir?.nama;
  final petugas = kasir != null
      ? 'Waitress: ${html.convert(waiter ?? '-')} · Kasir: ${html.convert(kasir)}'
      : (p.tunaiOlehWaitress && waiter != null
          ? 'Waitress: ${html.convert(waiter)} · Diterima waitress'
          : (waiter != null ? 'Waitress: ${html.convert(waiter)}' : null));
  final baris = p.detail.map((item) {
    final nama = html.convert(item.namaMenu);
    final catatan = item.catatan;
    return '''
<tr><td>${item.jumlah}× $nama
${catatan != null && catatan.isNotEmpty ? '<small>${html.convert(catatan)}</small>' : ''}
</td><td>${rupiah(item.subtotal)}</td></tr>''';
  }).join();

  return '''
<!doctype html>
<html lang="id">
<meta charset="utf-8">
<title>Struk $kode</title>
<style>
  @page { margin: 5mm; }
  body { font: 11pt system-ui, sans-serif; color: #111; max-width: 72mm; margin: auto; }
  h1 { font-size: 14pt; margin: 0; }
  p { margin: 4px 0; }
  table { border-collapse: collapse; width: 100%; margin-top: 12px; }
  tr { break-inside: avoid; }
  td { padding: 4px 0; vertical-align: top; overflow-wrap: anywhere; }
  td + td { text-align: right; white-space: nowrap; padding-left: 8px; }
  small { display: block; }
  tfoot { border-top: 1px solid; }
</style>
<h1>Aplikasi Coffee Shop</h1>
<p><strong>Pembayaran Lunas</strong></p>
<p>$kode · Meja $meja</p>
<p>${tanggalJam(p.waktuBayar ?? p.tanggal)} · ${p.labelMetodeBayar}</p>
${petugas != null ? '<p>$petugas</p>' : ''}
<table>
<tbody>$baris</tbody>
<tfoot>
<tr><td>Total</td><td>${rupiah(p.total)}</td></tr>
<tr><td>Bayar</td><td>${rupiah(p.bayar ?? p.total)}</td></tr>
${p.metodeBayar == 'tunai' ? '<tr><td>Kembalian</td><td>${rupiah(p.kembalian ?? 0)}</td></tr>' : ''}
</tfoot>
</table>
</html>''';
}
